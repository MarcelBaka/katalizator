; =============================================================================
;
;   CHEMIA BEZ GRANIC  (Chemistry Without Borders)
;   Logiczno-zrecznosciowa gra retro dla DOS - plik wykonywalny .COM
;   Czysty asembler x86 (NASM), 16-bitowy tryb rzeczywisty, VGA Mode 13h.
;
;   Kompilacja:  nasm -f bin main.asm -o chemia.com
;
;   UKLAD PAMIECI
;   -------------
;   CS = DS = ES = SS = segment programu (.COM, org 100h)
;     0000-00FF  PSP
;     0100-....  kod + dane inicjalizowane (ten plik i moduly %include)
;     ....-....  BSS: zmienne, sprite'y generowane w locie (~4 KB), zerowane
;                przy starcie (DOS nie zeruje pamieci za obrazem pliku)
;     ....-FFFE  stos (SP ustawiony przez DOS na koniec segmentu)
;   Blok programu jest zmniejszany do 64 KB (INT 21h/4Ah), a nastepnie z DOS
;   alokowane sa dwa osobne segmenty po 64000 bajtow (INT 21h/48h):
;     seg_bg    - statyczne tlo sceny (plansza, panel HUD, napisy)
;     seg_back  - bufor tylny: tlo + elementy ruchome, kopiowany do A000h
;                 w czasie powrotu pionowego (podwojne buforowanie)
;   Dzieki temu plik .COM pozostaje maly, a bufory nie zajmuja segmentu kodu.
;
; =============================================================================

        cpu     386
        bits    16
        org     100h

section .text
        jmp     start

section .bss
bss_start:
section .text

%include "vga.asm"
%include "sprites.asm"
%include "sound.asm"
%include "levels.asm"

; -----------------------------------------------------------------------------
;  Stale gry
; -----------------------------------------------------------------------------
BOARD_X         equ 4
BOARD_Y         equ 20
CELL            equ 16
ANIM_SPEED      equ 8                   ; piksele na tykniecie zegara (18.2 Hz)
MAX_SLIDE       equ 40                  ; zabezpieczenie przed petla portali

%ifndef START_LEVEL
START_LEVEL     equ 0                   ; nasm -dSTART_LEVEL=n : start od poziomu n+1 (testy)
%endif

ST_MENU         equ 0
ST_PLAY         equ 1
ST_CLEAR        equ 2
ST_OVER         equ 3
ST_WIN          equ 4

ACT_NONE        equ 0
ACT_UP          equ 1
ACT_DOWN        equ 2
ACT_LEFT        equ 3
ACT_RIGHT       equ 4
ACT_FIRE        equ 5
ACT_RESTART     equ 6
ACT_ESC         equ 7

NUM_BOUNCERS    equ 10
BOX_X           equ 18
BOX_W           equ 284
BOX_H           equ 40

; =============================================================================
;  PUNKT WEJSCIA
; =============================================================================
start:
        cld
        ; --- wyzeruj BSS ---
        mov     di, bss_start
        mov     cx, bss_end - bss_start
        xor     al, al
        rep     stosb

        ; --- zmniejsz blok pamieci programu do 64 KB ---
        mov     bx, 1000h               ; 4096 paragrafow = 64 KB
        mov     ah, 4Ah                 ; ES = PSP
        int     21h
        jc      mem_error

        ; --- przydziel dwa bufory ekranu po 64000 bajtow ---
        mov     bx, 0FA0h               ; 4000 paragrafow
        mov     ah, 48h
        int     21h
        jc      mem_error
        mov     [seg_back], ax
        mov     bx, 0FA0h
        mov     ah, 48h
        int     21h
        jc      mem_error
        mov     [seg_bg], ax

        call    vga_init
        call    gen_sprites
        call    update_ticks
        mov     word [elapsed], 0
        call    menu_enter

; =============================================================================
;  PETLA GLOWNA - maszyna stanow
; =============================================================================
main_loop:
        call    update_ticks
        call    sound_update
        call    read_key
        movzx   bx, byte [state]
        shl     bx, 1
        call    [state_handlers+bx]
        call    flip
        cmp     byte [quit_flag], 0
        je      main_loop

        ; --- wyjscie do DOS ---
        call    sound_stop
        call    vga_text_mode
        mov     dx, msg_bye
        mov     ah, 09h
        int     21h
        mov     ax, 4C00h
        int     21h

mem_error:
        mov     dx, msg_mem
        mov     ah, 09h
        int     21h
        mov     ax, 4C01h
        int     21h

state_handlers:
        dw      menu_frame
        dw      play_frame
        dw      clear_frame
        dw      gameover_frame
        dw      victory_frame

; -----------------------------------------------------------------------------
; update_ticks - odczyt licznika BIOS 0040:006Ch (18.2 Hz).
;   cur_tick = mlodsze slowo licznika, elapsed = tykniecia od poprzedniej klatki
; -----------------------------------------------------------------------------
update_ticks:
        push    es
        xor     ax, ax
        mov     es, ax
        cli
        mov     ax, [es:046Ch]
        sti
        pop     es
        mov     bx, ax
        sub     bx, [cur_tick]
        mov     [cur_tick], ax
        cmp     bx, 18
        jbe     .ok
        mov     bx, 18                  ; ogranicz skok (np. po przelaczeniu okna)
.ok:
        mov     [elapsed], bx
        ret

; -----------------------------------------------------------------------------
; read_key - nieblokujacy odczyt klawiatury -> key_action
; -----------------------------------------------------------------------------
read_key:
        mov     byte [key_action], ACT_NONE
        mov     ah, 01h
        int     16h
        jz      .ret
        xor     ah, ah
        int     16h
        mov     bl, al
        or      bl, 20h                 ; litery -> male
        cmp     bl, 'w'
        je      .up
        cmp     bl, 's'
        je      .down
        cmp     bl, 'a'
        je      .left
        cmp     bl, 'd'
        je      .right
        cmp     bl, 'r'
        je      .restart
        cmp     al, ' '
        je      .fire
        cmp     al, 0Dh
        je      .fire
        cmp     al, 1Bh
        je      .esc
        test    al, al                  ; klawisze rozszerzone: AL = 0 lub E0h
        jz      .ext
        cmp     al, 0E0h
        jne     .ret
.ext:
        cmp     ah, 48h
        je      .up
        cmp     ah, 50h
        je      .down
        cmp     ah, 4Bh
        je      .left
        cmp     ah, 4Dh
        je      .right
        jmp     .ret
.up:    mov     byte [key_action], ACT_UP
        ret
.down:  mov     byte [key_action], ACT_DOWN
        ret
.left:  mov     byte [key_action], ACT_LEFT
        ret
.right: mov     byte [key_action], ACT_RIGHT
        ret
.fire:  mov     byte [key_action], ACT_FIRE
        ret
.restart:
        mov     byte [key_action], ACT_RESTART
        ret
.esc:   mov     byte [key_action], ACT_ESC
.ret:
        ret

;                 -   G   D   L   P
dir_dx:         db 0,  0,  0, -1,  1
dir_dy:         db 0, -1,  1,  0,  0

; -----------------------------------------------------------------------------
; blink - ZF = 0 w "jasnej" fazie migania (okres ~0.9 s)
; -----------------------------------------------------------------------------
blink:
        test    byte [cur_tick], 8
        ret

; =============================================================================
;  STAN: MENU (ekran tytulowy)
; =============================================================================
menu_enter:
        mov     byte [state], ST_MENU
        mov     word [box_y], 50
        call    init_bouncers
        call    compose_menu_bg
        ret

compose_menu_bg:
        call    es_bg
        mov     al, 1
        call    clear_es
        xor     bx, bx
        xor     dx, dx
        mov     cx, SCR_W
        mov     si, 42
        mov     al, 81
        call    fill_rect
        mov     dx, 42
        mov     si, 1
        mov     al, 11
        call    fill_rect

        mov     si, str_title
        mov     dx, 8
        mov     cl, 2
        mov     ah, 13
        mov     al, 0
        call    draw_big_c
        mov     si, str_subtitle
        mov     dx, 29
        mov     ah, 14
        call    draw_string_c

        call    draw_box_frame

        mov     si, menu_lines
        mov     dx, 98
.line:
        lodsb
        test    al, al
        jz      .lines_done
        mov     ah, al
        call    draw_string_c
.skip:
        lodsb
        test    al, al
        jnz     .skip
        add     dx, 10
        jmp     .line
.lines_done:
        mov     si, str_esc_dos
        mov     dx, 186
        mov     ah, 15
        call    draw_string_c
        ret

menu_frame:
        mov     al, [key_action]
        cmp     al, ACT_FIRE
        jne     .no_start
        call    start_game
        ret
.no_start:
        cmp     al, ACT_ESC
        jne     .no_quit
        mov     byte [quit_flag], 1
        ret
.no_quit:
        call    update_bouncers
        call    copy_bg_to_back
        call    es_back
        call    draw_bouncers
        ; --- przycisk START ---
        mov     bx, 116
        mov     dx, 158
        mov     cx, 88
        mov     si, 22
        mov     al, 10
        mov     ah, 11
        call    blink
        jz      .dim
        mov     al, 81
        mov     ah, 13
.dim:
        call    bevel_box
        mov     si, str_start
        mov     dx, 165
        mov     ah, 12
        call    blink
        jz      .txt
        mov     ah, 13
.txt:
        call    draw_string_c
        ret

; -----------------------------------------------------------------------------
; start_game / start_level
; -----------------------------------------------------------------------------
start_game:
        mov     byte [level], START_LEVEL
        mov     word [score], 0
        mov     si, sfx_go
        call    sound_play
        call    start_level
        ret

start_level:
        call    load_level
        call    compose_play_bg
        mov     byte [state], ST_PLAY
        ret

; =============================================================================
;  STAN: GRA
; =============================================================================
play_frame:
        mov     al, [key_action]
        cmp     al, ACT_ESC
        jne     .n1
        call    sound_stop
        call    menu_enter
        ret
.n1:
        cmp     al, ACT_RESTART
        jne     .n2
        call    restart_level
        jmp     .after_input
.n2:
        cmp     byte [moving], 0
        jne     .after_input            ; podczas poslizgu ignoruj sterowanie
        cmp     al, ACT_FIRE
        jne     .n3
        call    toggle_grab
        jmp     .after_input
.n3:
        cmp     al, ACT_UP
        jb      .after_input
        cmp     al, ACT_RIGHT
        ja      .after_input
        cmp     byte [selected], 0FFh
        je      .cursor
        call    start_slide
        jmp     .after_input
.cursor:
        call    move_cursor
.after_input:
        call    update_slide
        cmp     byte [state], ST_PLAY
        jne     .render
        call    sync_cursor
        call    update_timer
        cmp     byte [state], ST_PLAY
        jne     .ret                    ; przejscie do GAME OVER
.render:
        call    render_play
.ret:
        ret

; -----------------------------------------------------------------------------
; restart_level - przywraca uklad poczatkowy (czas biegnie dalej)
; -----------------------------------------------------------------------------
restart_level:
        push    word [time_left]
        push    word [time_frac]
        call    load_level
        pop     word [time_frac]
        pop     word [time_left]
        mov     si, sfx_release
        call    sound_play
        ret

; -----------------------------------------------------------------------------
; move_cursor - AL = kierunek
; -----------------------------------------------------------------------------
move_cursor:
        movzx   bx, al
        mov     dl, [cur_x]
        add     dl, [dir_dx+bx]
        cmp     dl, BRD_W
        jae     .ret
        mov     dh, [cur_y]
        add     dh, [dir_dy+bx]
        cmp     dh, BRD_H
        jae     .ret
        mov     [cur_x], dl
        mov     [cur_y], dh
.ret:
        ret

; -----------------------------------------------------------------------------
; sync_cursor - kursor podaza za wybranym atomem
; -----------------------------------------------------------------------------
sync_cursor:
        movzx   si, byte [selected]
        cmp     si, 0FFh
        je      .ret
        mov     al, [atom_x+si]
        mov     [cur_x], al
        mov     al, [atom_y+si]
        mov     [cur_y], al
.ret:
        ret

; -----------------------------------------------------------------------------
; toggle_grab - chwyc atom pod kursorem / pusc wybrany atom
; -----------------------------------------------------------------------------
toggle_grab:
        cmp     byte [selected], 0FFh
        jne     .release
        mov     dl, [cur_x]
        mov     dh, [cur_y]
        mov     byte [skip_atom], 0FFh
        call    atom_at
        cmp     al, 0FFh
        je      .nothing
        mov     [selected], al
        mov     si, sfx_select
        call    sound_play
        ret
.nothing:
        mov     si, sfx_blocked
        call    sound_play
        ret
.release:
        mov     byte [selected], 0FFh
        mov     si, sfx_release
        call    sound_play
        ret

; -----------------------------------------------------------------------------
; start_slide - AL = kierunek; wprawia wybrany atom w ruch
; -----------------------------------------------------------------------------
start_slide:
        movzx   bx, al
        mov     al, [dir_dx+bx]
        mov     [mov_dx], al
        mov     al, [dir_dy+bx]
        mov     [mov_dy], al
        movzx   si, byte [selected]
        mov     ax, si
        mov     [skip_atom], al
        mov     dl, [atom_x+si]
        add     dl, [mov_dx]
        mov     dh, [atom_y+si]
        add     dh, [mov_dy]
        mov     bl, [atom_k+si]
        call    can_enter
        jc      .blocked
        mov     byte [moving], 1
        mov     byte [mov_off], 0
        mov     byte [mov_steps], 0
        cmp     word [moves], 999
        jae     .ret
        inc     word [moves]
.ret:
        ret
.blocked:
        mov     si, sfx_blocked
        call    sound_play
        ret

; -----------------------------------------------------------------------------
; update_slide - animacja poslizgu sterowana zegarem BIOS: ANIM_SPEED pikseli
;                na kazde tykniecie, niezaleznie od szybkosci procesora
; -----------------------------------------------------------------------------
update_slide:
        cmp     byte [moving], 0
        je      .ret
        mov     cx, [elapsed]
        test    cx, cx
        jz      .ret
.tick:
        add     byte [mov_off], ANIM_SPEED
        cmp     byte [mov_off], CELL
        jb      .next
        mov     byte [mov_off], 0
        mov     byte [teleported], 0
        movzx   si, byte [selected]
        mov     al, [mov_dx]
        add     [atom_x+si], al
        mov     al, [mov_dy]
        add     [atom_y+si], al
        inc     byte [mov_steps]
        ; --- portal katalizatora: przeniesienie z zachowaniem pedu ---
        mov     dl, [atom_x+si]
        mov     dh, [atom_y+si]
        call    cell_at
        cmp     al, CELL_PA
        jne     .not_a
        mov     al, [portB_x]
        mov     [atom_x+si], al
        mov     al, [portB_y]
        mov     [atom_y+si], al
        jmp     .teleport
.not_a:
        cmp     al, CELL_PB
        jne     .check
        mov     al, [portA_x]
        mov     [atom_x+si], al
        mov     al, [portA_y]
        mov     [atom_y+si], al
.teleport:
        mov     byte [teleported], 1
        push    si
        mov     si, sfx_portal
        call    sound_play
        pop     si
.check:
        mov     dl, [atom_x+si]
        add     dl, [mov_dx]
        mov     dh, [atom_y+si]
        add     dh, [mov_dy]
        mov     bl, [atom_k+si]
        mov     ax, si
        mov     [skip_atom], al
        call    can_enter
        jc      .stop
        cmp     byte [mov_steps], MAX_SLIDE
        jae     .stop
.next:
        dec     cx
        jnz     .tick
.ret:
        ret
.stop:
        mov     byte [moving], 0
        mov     byte [mov_off], 0
        cmp     byte [teleported], 0
        jne     .quiet
        mov     si, sfx_hit
        call    sound_play
.quiet:
        call    check_win
        jnc     .ret
        call    level_clear_enter
        ret

; -----------------------------------------------------------------------------
; update_timer - odliczanie czasu: 182 tykniecia = 10 sekund
; -----------------------------------------------------------------------------
update_timer:
        mov     ax, [elapsed]
        imul    ax, ax, 10
        add     [time_frac], ax
.loop:
        cmp     word [time_frac], 182
        jb      .check
        sub     word [time_frac], 182
        cmp     word [time_left], 0
        je      .check
        dec     word [time_left]
        cmp     word [time_left], 10
        ja      .loop
        cmp     byte [sfx_active], 0    ; ostatnie 10 s - tykanie
        jne     .loop
        mov     si, sfx_tick
        call    sound_play
        jmp     .loop
.check:
        cmp     word [time_left], 0
        jne     .ret
        call    gameover_enter
.ret:
        ret

; -----------------------------------------------------------------------------
; atom_screen_pos - SI = indeks atomu -> BX, DX = pozycja na ekranie
;                   (uwzglednia przesuniecie animowanego poslizgu)
; -----------------------------------------------------------------------------
atom_screen_pos:
        push    ax
        push    cx
        movzx   bx, byte [atom_x+si]
        shl     bx, 4
        add     bx, BOARD_X
        movzx   dx, byte [atom_y+si]
        shl     dx, 4
        add     dx, BOARD_Y
        cmp     byte [moving], 0
        je      .ret
        mov     ax, si
        cmp     al, [selected]
        jne     .ret
        movzx   cx, byte [mov_off]
        movsx   ax, byte [mov_dx]
        imul    ax, cx
        add     bx, ax
        movsx   ax, byte [mov_dy]
        imul    ax, cx
        add     dx, ax
.ret:
        pop     cx
        pop     ax
        ret

; -----------------------------------------------------------------------------
; render_play - tlo + portale + atomy + kursor + dynamiczne pola HUD
; -----------------------------------------------------------------------------
render_play:
        call    copy_bg_to_back
        call    es_back
        ; --- portale ---
        mov     ah, [cur_tick]
        neg     ah
        and     ah, 7
        cmp     byte [portA_x], 0FFh
        je      .no_a
        movzx   bx, byte [portA_x]
        shl     bx, 4
        add     bx, BOARD_X
        movzx   dx, byte [portA_y]
        shl     dx, 4
        add     dx, BOARD_Y
        mov     al, 56
        mov     cl, 4
        call    draw_portal
.no_a:
        cmp     byte [portB_x], 0FFh
        je      .no_b
        movzx   bx, byte [portB_x]
        shl     bx, 4
        add     bx, BOARD_X
        movzx   dx, byte [portB_y]
        shl     dx, 4
        add     dx, BOARD_Y
        mov     al, 64
        mov     cl, 5
        call    draw_portal
.no_b:
        ; --- atomy ---
        xor     si, si
.atom:
        movzx   ax, byte [natoms]
        cmp     si, ax
        jae     .atoms_done
        call    atom_screen_pos
        mov     al, [atom_k+si]
        call    draw_atom_px
        inc     si
        jmp     .atom
.atoms_done:
        ; --- kursor (tylko w trakcie gry) ---
        cmp     byte [state], ST_PLAY
        jne     .hud
        movzx   si, byte [selected]
        cmp     si, 0FFh
        je      .free_cursor
        call    atom_screen_pos
        mov     al, 51
        call    blink
        jz      .draw_cur
        mov     al, 53
        jmp     .draw_cur
.free_cursor:
        movzx   bx, byte [cur_x]
        shl     bx, 4
        add     bx, BOARD_X
        movzx   dx, byte [cur_y]
        shl     dx, 4
        add     dx, BOARD_Y
        mov     al, 50
        call    blink
        jz      .draw_cur
        mov     al, 13
.draw_cur:
        call    draw_cursor
.hud:
        call    draw_hud_dynamic
        ret

; -----------------------------------------------------------------------------
; draw_hud_dynamic - ruchy, czas (M:SS), punkty
; -----------------------------------------------------------------------------
draw_hud_dynamic:
        mov     ax, [moves]
        mov     cx, 3
        mov     bx, 262
        mov     dx, 124
        mov     si, 12
        call    draw_number
        ; czas
        mov     si, 12
        cmp     word [time_left], 20
        ja      .tcol
        call    blink
        jz      .tcol
        mov     si, 52
.tcol:
        mov     ax, [time_left]
        xor     dx, dx
        mov     cx, 60
        div     cx                      ; AX = minuty, DX = sekundy
        push    dx
        mov     cx, 1
        mov     bx, 262
        mov     dx, 136
        call    draw_number
        mov     ax, si
        mov     ah, al
        mov     al, ':'
        add     bx, 8
        call    draw_char
        pop     ax
        mov     cx, 2
        add     bx, 8
        call    draw_number
        ; punkty
        mov     ax, [score]
        mov     cx, 5
        mov     bx, 262
        mov     dx, 148
        mov     si, 13
        call    draw_number
        ret

; -----------------------------------------------------------------------------
; compose_play_bg - statyczne tlo: plansza laboratoryjna i panel HUD
; -----------------------------------------------------------------------------
compose_play_bg:
        call    es_bg
        mov     al, 1
        call    clear_es
        ; tytul nad plansza
        mov     si, str_title
        mov     ah, 13
        mov     dx, 6
        call    draw_string_bc
        ; ramka planszy
        mov     bx, BOARD_X-3
        mov     dx, BOARD_Y-3
        mov     cx, BRD_W*CELL+6
        mov     si, BRD_H*CELL+6
        mov     al, 11
        call    rect_outline
        mov     bx, BOARD_X-2
        mov     dx, BOARD_Y-2
        mov     cx, BRD_W*CELL+4
        mov     si, BRD_H*CELL+4
        mov     al, 0
        call    rect_outline
        mov     bx, BOARD_X-1
        mov     dx, BOARD_Y-1
        mov     cx, BRD_W*CELL+2
        mov     si, BRD_H*CELL+2
        mov     al, 15
        call    rect_outline
        ; plytki
        xor     di, di                  ; indeks pola
        xor     cx, cx                  ; CL = x, CH = y
.tile:
        movzx   bx, cl
        shl     bx, 4
        add     bx, BOARD_X
        movzx   dx, ch
        shl     dx, 4
        add     dx, BOARD_Y
        mov     al, [board+di]
        mov     si, tile_wall
        cmp     al, CELL_WALL
        je      .put
        mov     si, tile_membrane
        cmp     al, CELL_MEMB
        je      .put
        mov     si, tile_floor0
        mov     al, cl
        xor     al, ch
        test    al, 1
        jz      .put
        mov     si, tile_floor1
.put:
        push    di
        call    draw_tile
        pop     di
        inc     di
        inc     cl
        cmp     cl, BRD_W
        jb      .tile
        xor     cl, cl
        inc     ch
        cmp     ch, BRD_H
        jb      .tile
        ; wskazowka pod plansza
        call    lvl_rec
        mov     si, [bx+LVL_TIP]
        mov     ah, 14
        mov     dx, 187
        call    draw_string_bc

        ; --- panel HUD ---
        mov     bx, 202
        mov     dx, 2
        mov     cx, 116
        mov     si, 196
        mov     al, 10
        mov     ah, 11
        call    bevel_box
        mov     si, str_level
        mov     ah, 13
        mov     bx, 208
        mov     dx, 8
        call    draw_string_sh
        movzx   ax, byte [level]
        inc     ax
        mov     cx, 1
        mov     bx, 264
        mov     si, 13
        call    draw_number
        mov     si, str_of5
        mov     ah, 13
        mov     bx, 272
        call    draw_string_sh

        call    lvl_rec
        mov     si, [bx+LVL_THEME]
        mov     ah, 14
        mov     bx, 208
        mov     dx, 20
        call    draw_string_sh
        call    lvl_rec
        mov     si, [bx+LVL_NAME]
        mov     ah, 12
        mov     bx, 208
        mov     dx, 32
        call    draw_string_sh
        call    lvl_rec
        mov     si, [bx+LVL_FORM]
        mov     ah, 13
        mov     bx, 208
        mov     dx, 44
        call    draw_string_sh

        ; okno podgladu czasteczki docelowej
        mov     bx, 206
        mov     dx, 58
        mov     cx, 108
        mov     si, 58
        mov     al, 0
        mov     ah, 11
        call    bevel_box
        call    draw_preview

        mov     si, str_moves
        mov     ah, 15
        mov     bx, 208
        mov     dx, 124
        call    draw_string_sh
        mov     si, str_time
        mov     dx, 136
        call    draw_string_sh
        mov     si, str_points
        mov     dx, 148
        call    draw_string_sh
        mov     si, str_help1
        mov     ah, 55
        mov     dx, 164
        call    draw_string_sh
        mov     si, str_help2
        mov     dx, 174
        call    draw_string_sh
        mov     si, str_help3
        mov     dx, 184
        call    draw_string_sh
        ret

; -----------------------------------------------------------------------------
; draw_preview - mini-podglad czasteczki docelowej w panelu HUD
; -----------------------------------------------------------------------------
draw_preview:
        call    lvl_rec
        mov     si, [bx+LVL_PAT]
        movzx   ax, byte [si]           ; szerokosc wzorca
        mov     [pat_w], al
        shl     ax, 4
        neg     ax
        add     ax, 108
        shr     ax, 1
        add     ax, 206
        mov     [pv_x0], ax
        movzx   ax, byte [si+1]         ; wysokosc wzorca
        mov     [pat_h], al
        shl     ax, 4
        neg     ax
        add     ax, 58
        shr     ax, 1
        add     ax, 58
        mov     [pv_y0], ax
        add     si, 2
        xor     cx, cx                  ; CL = px, CH = py
.cell:
        lodsb
        cmp     al, '.'
        je      .next
        sub     al, 'a'-1
        movzx   bx, cl
        shl     bx, 4
        add     bx, [pv_x0]
        movzx   dx, ch
        shl     dx, 4
        add     dx, [pv_y0]
        call    draw_atom_px
.next:
        inc     cl
        cmp     cl, [pat_w]
        jb      .cell
        xor     cl, cl
        inc     ch
        cmp     ch, [pat_h]
        jb      .cell
        ret

; -----------------------------------------------------------------------------
; draw_string_bc - napis wysrodkowany nad/pod plansza: SI, AH, DX
; -----------------------------------------------------------------------------
draw_string_bc:
        push    bx
        push    cx
        call    str_len
        mov     bx, cx
        shl     bx, 3
        neg     bx
        add     bx, BRD_W*CELL
        sar     bx, 1
        add     bx, BOARD_X
        call    draw_string_sh
        pop     cx
        pop     bx
        ret

; =============================================================================
;  STAN: LEVEL_CLEAR - reakcja syntezy (blysk + dzwiek)
; =============================================================================
level_clear_enter:
        mov     byte [state], ST_CLEAR
        mov     ax, [cur_tick]
        mov     [clear_start], ax
        mov     byte [selected], 0FFh
        ; premia = 250*poziom + 5*sekundy + 10*max(0, 60-ruchy)
        movzx   ax, byte [level]
        inc     ax
        imul    bx, ax, 250
        mov     ax, [time_left]
        imul    ax, ax, 5
        add     bx, ax
        mov     ax, 60
        sub     ax, [moves]
        jle     .no_move_bonus
        imul    ax, ax, 10
        add     bx, ax
.no_move_bonus:
        mov     [bonus], bx
        add     [score], bx
        mov     si, sfx_synth
        call    sound_play
        ret

clear_frame:
        mov     ax, [cur_tick]
        sub     ax, [clear_start]
        mov     [clear_t], ax
        mov     al, [key_action]
        cmp     al, ACT_ESC
        jne     .no_esc
        call    sound_stop
        call    menu_enter
        ret
.no_esc:
        cmp     word [clear_t], 100
        jae     .advance
        cmp     al, ACT_FIRE
        jne     .render
        cmp     word [clear_t], 18
        jb      .render
.advance:
        inc     byte [level]
        cmp     byte [level], NUM_LEVELS
        jb      .next_level
        call    victory_enter
        ret
.next_level:
        call    start_level
        ret

.render:
        call    render_play
        cmp     word [clear_t], 8
        jae     .banner
        ; --- blysk: kolor 80 gasnie od bieli ---
        mov     ax, [clear_t]
        imul    ax, ax, 7
        mov     bl, 63
        sub     bl, al
        mov     bh, bl
        mov     cl, bl
        mov     al, 80
        call    pal_set
        mov     bx, BOARD_X
        mov     dx, BOARD_Y
        mov     cx, BRD_W*CELL
        mov     si, BRD_H*CELL
        mov     al, 80
        call    fill_rect
        ret
.banner:
        ; --- ramka wokol zsyntetyzowanej czasteczki ---
        call    lvl_rec
        mov     si, [bx+LVL_PAT]
        movzx   cx, byte [si]
        shl     cx, 4
        add     cx, 4
        movzx   di, byte [si+1]
        shl     di, 4
        add     di, 4
        movzx   bx, byte [match_x]
        shl     bx, 4
        add     bx, BOARD_X-2
        movzx   dx, byte [match_y]
        shl     dx, 4
        add     dx, BOARD_Y-2
        mov     si, di
        mov     al, 13
        call    blink
        jz      .hl
        mov     al, 12
.hl:
        call    rect_outline
        inc     bx
        inc     dx
        sub     cx, 2
        sub     si, 2
        call    rect_outline
        ; --- baner: na dole planszy, chyba ze zaslonilby czasteczke ---
        mov     ax, 136
        mov     cl, [match_y]
        add     cl, [pat_h]
        cmp     cl, 8                   ; czasteczka siega wiersza 7..9?
        jb      .bpos
        mov     ax, 24
.bpos:
        mov     [banner_y], ax
        mov     bx, 22
        mov     dx, ax
        mov     cx, 156
        mov     si, 40
        mov     al, 10
        mov     ah, 13
        call    bevel_box
        mov     si, str_synth
        mov     ah, 13
        mov     dx, [banner_y]
        add     dx, 5
        call    draw_string_bc
        mov     si, str_bonus
        mov     ah, 12
        mov     bx, 52
        add     dx, 12
        call    draw_string_sh
        mov     ax, [bonus]
        mov     cx, 4
        mov     bx, 116
        mov     si, 53
        call    draw_number
        cmp     word [clear_t], 18
        jb      .ret
        call    blink
        jz      .ret
        mov     si, str_next
        mov     ah, 14
        add     dx, 12
        call    draw_string_bc
.ret:
        ret

; =============================================================================
;  STAN: GAME OVER
; =============================================================================
gameover_enter:
        mov     byte [state], ST_OVER
        mov     byte [moving], 0
        mov     si, sfx_gameover
        call    sound_play
        call    es_bg
        mov     al, 1
        call    clear_es
        xor     bx, bx
        mov     dx, 28
        mov     cx, SCR_W
        mov     si, 40
        mov     al, 81
        call    fill_rect
        mov     si, str_gameover
        mov     dx, 36
        mov     cl, 3
        mov     ah, 52
        mov     al, 0
        call    draw_big_c
        mov     si, str_timeout
        mov     dx, 84
        mov     ah, 14
        call    draw_string_c
        mov     si, str_level
        mov     ah, 12
        mov     bx, 112
        mov     dx, 104
        call    draw_string_sh
        movzx   ax, byte [level]
        inc     ax
        mov     cx, 1
        mov     bx, 176
        mov     si, 13
        call    draw_number
        mov     si, str_of5
        mov     ah, 13
        mov     bx, 184
        call    draw_string_sh
        mov     si, str_result
        mov     ah, 12
        mov     bx, 112
        mov     dx, 118
        call    draw_string_sh
        mov     ax, [score]
        mov     cx, 5
        mov     bx, 168
        mov     si, 13
        call    draw_number
        ; dekoracja: rozbite atomy
        mov     al, 5
        mov     bx, 60
        mov     dx, 140
        call    draw_atom_px
        mov     al, 9
        mov     bx, 152
        mov     dx, 146
        call    draw_atom_px
        mov     al, 1
        mov     bx, 244
        mov     dx, 138
        call    draw_atom_px
        ret

gameover_frame:
        mov     al, [key_action]
        cmp     al, ACT_FIRE
        je      .menu
        cmp     al, ACT_ESC
        je      .menu
        call    copy_bg_to_back
        call    es_back
        call    blink
        jz      .ret
        mov     si, str_to_menu
        mov     ah, 12
        mov     dx, 176
        call    draw_string_c
.ret:
        ret
.menu:
        call    sound_stop
        call    menu_enter
        ret

; =============================================================================
;  STAN: ZWYCIESTWO
; =============================================================================
victory_enter:
        mov     byte [state], ST_WIN
        mov     si, sfx_victory
        call    sound_play
        mov     word [box_y], 82
        call    init_bouncers
        call    es_bg
        mov     al, 1
        call    clear_es
        xor     bx, bx
        xor     dx, dx
        mov     cx, SCR_W
        mov     si, 42
        mov     al, 81
        call    fill_rect
        mov     si, str_victory
        mov     dx, 9
        mov     cl, 3
        mov     ah, 13
        mov     al, 0
        call    draw_big_c
        mov     si, str_vic1
        mov     dx, 50
        mov     ah, 12
        call    draw_string_c
        mov     si, str_vic2
        mov     dx, 62
        mov     ah, 14
        call    draw_string_c
        call    draw_box_frame
        mov     si, str_final
        mov     dx, 132
        mov     ah, 12
        call    draw_string_c
        mov     ax, [score]
        mov     cx, 5
        call    num_to_str
        mov     dx, 146
        mov     cl, 2
        mov     ah, 53
        mov     al, 0
        call    draw_big_c
        ret

victory_frame:
        mov     al, [key_action]
        cmp     al, ACT_FIRE
        je      .menu
        cmp     al, ACT_ESC
        je      .menu
        call    update_bouncers
        call    copy_bg_to_back
        call    es_back
        call    draw_bouncers
        call    blink
        jz      .ret
        mov     si, str_to_menu
        mov     ah, 12
        mov     dx, 178
        call    draw_string_c
.ret:
        ret
.menu:
        call    sound_stop
        call    menu_enter
        ret

; =============================================================================
;  Animowane "czasteczki gazu" na ekranie tytulowym i zwyciestwa
; =============================================================================
draw_box_frame:
        mov     bx, BOX_X-2
        mov     dx, [box_y]
        sub     dx, 2
        mov     cx, BOX_W+4
        mov     si, BOX_H+4
        mov     al, 10
        mov     ah, 11
        call    bevel_box
        ret

init_bouncers:
        mov     si, bnc_init
        xor     di, di
.l:
        lodsw
        add     ax, BOX_X
        mov     [bnc_x+di], ax
        lodsw
        add     ax, [box_y]
        mov     [bnc_y+di], ax
        lodsw
        mov     [bnc_vx+di], ax
        lodsw
        mov     [bnc_vy+di], ax
        lodsw
        mov     [bnc_k+di], ax
        add     di, 2
        cmp     di, NUM_BOUNCERS*2
        jb      .l
        ret

update_bouncers:
        mov     cx, [elapsed]
        jcxz    .ret
.tick:
        xor     di, di
.b:
        ; os X
        mov     ax, [bnc_x+di]
        add     ax, [bnc_vx+di]
        cmp     ax, BOX_X
        jge     .x1
        mov     ax, BOX_X
        neg     word [bnc_vx+di]
.x1:
        cmp     ax, BOX_X+BOX_W-16
        jle     .x2
        mov     ax, BOX_X+BOX_W-16
        neg     word [bnc_vx+di]
.x2:
        mov     [bnc_x+di], ax
        ; os Y
        mov     bx, [box_y]
        mov     ax, [bnc_y+di]
        add     ax, [bnc_vy+di]
        cmp     ax, bx
        jge     .y1
        mov     ax, bx
        neg     word [bnc_vy+di]
.y1:
        add     bx, BOX_H-16
        cmp     ax, bx
        jle     .y2
        mov     ax, bx
        neg     word [bnc_vy+di]
.y2:
        mov     [bnc_y+di], ax
        add     di, 2
        cmp     di, NUM_BOUNCERS*2
        jb      .b
        loop    .tick
.ret:
        ret

draw_bouncers:
        xor     di, di
.l:
        mov     bx, [bnc_x+di]
        mov     dx, [bnc_y+di]
        mov     al, [bnc_k+di]
        call    draw_atom_px
        add     di, 2
        cmp     di, NUM_BOUNCERS*2
        jb      .l
        ret

; pozycja startowa wzgledem pudelka (x, y), predkosc (vx, vy) w px/tykniecie, rodzaj
bnc_init:
        dw  10,  4,  2,  1,  9
        dw  40, 20, -1,  2,  5
        dw  80,  8,  3, -1,  1
        dw 120, 14, -2,  1, 10
        dw 150,  2,  1, -2,  8
        dw 180, 18, -3, -1,  2
        dw 210, 10,  2,  2,  6
        dw 240, 22, -1, -2,  3
        dw 262,  6, -2,  1,  7
        dw 100, 24,  1, -1,  4

; =============================================================================
;  Napisy (bez polskich znakow diakrytycznych - czcionka ASCII)
; =============================================================================
str_title:      db "CHEMIA BEZ GRANIC", 0
str_subtitle:   db "CHEMISTRY WITHOUT BORDERS", 0
str_start:      db "START", 0
str_esc_dos:    db "ESC - WYJSCIE DO DOS", 0
menu_lines:
        db 12, "ULOZ CZASTECZKE Z PODGLADU NA PLANSZY", 0
        db 15, "STRZALKI/WASD: KURSOR LUB RZUT ATOMU", 0
        db 15, "SPACJA/ENTER: CHWYC / PUSC ATOM", 0
        db 15, "R: RESTART POZIOMU   ESC: MENU", 0
        db 55, "PORTAL A-B PRZENOSI ATOM ZA GRANICE", 0
        db 14, "MEMBRANA PRZEPUSZCZA TYLKO WODOR H", 0
        db 0
str_level:      db "POZIOM", 0
str_of5:        db "/5", 0
str_moves:      db "RUCHY:", 0
str_time:       db "CZAS:", 0
str_points:     db "PUNKTY:", 0
str_help1:      db "SPACJA-CHWYC", 0
str_help2:      db "R-RESTART", 0
str_help3:      db "ESC-MENU", 0
str_synth:      db "SYNTEZA UDANA!", 0
str_bonus:      db "BONUS: +", 0
str_next:       db "SPACJA - DALEJ", 0
str_gameover:   db "KONIEC GRY", 0
str_timeout:    db "CZAS MINAL! REAKCJA NIEUKONCZONA", 0
str_result:     db "WYNIK:", 0
str_to_menu:    db "ENTER - POWROT DO MENU", 0
str_victory:    db "ZWYCIESTWO!", 0
str_vic1:       db "WSZYSTKIE CZASTECZKI ZSYNTETYZOWANE!", 0
str_vic2:       db "LABORATORIUM BEZ GRANIC GRATULUJE", 0
str_final:      db "WYNIK KONCOWY", 0
msg_mem:        db "CHEMIA BEZ GRANIC: za malo pamieci (potrzeba ~200 KB).", 13, 10, "$"
msg_bye:        db "CHEMIA BEZ GRANIC - dziekujemy za gre!", 13, 10, "$"

; =============================================================================
;  Zmienne gry (BSS)
; =============================================================================
section .bss
state           resb 1
quit_flag       resb 1
key_action      resb 1
cur_tick        resw 1
elapsed         resw 1
level           resb 1
score           resw 1
bonus           resw 1
moves           resw 1
time_left       resw 1
time_frac       resw 1
cur_x           resb 1
cur_y           resb 1
moving          resb 1
mov_dx          resb 1
mov_dy          resb 1
mov_off         resb 1
mov_steps       resb 1
teleported      resb 1
clear_start     resw 1
clear_t         resw 1
pv_x0           resw 1
pv_y0           resw 1
box_y           resw 1
banner_y        resw 1
bnc_x           resw NUM_BOUNCERS
bnc_y           resw NUM_BOUNCERS
bnc_vx          resw NUM_BOUNCERS
bnc_vy          resw NUM_BOUNCERS
bnc_k           resw NUM_BOUNCERS
bss_end:
