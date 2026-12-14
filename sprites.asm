; =============================================================================
;  sprites.asm  -  proceduralnie generowane grafiki 16x16: atomy (kolory CPK,
;                  cieniowanie 3D, wypustki wiazan), plytki podlogi, sciany,
;                  membrany, portale oraz kursor. Procedury blitowania.
; =============================================================================

ELEM_H          equ 0
ELEM_C          equ 1
ELEM_O          equ 2
ELEM_N          equ 3
NUM_KINDS       equ 10

; -----------------------------------------------------------------------------
;  Rodzaje atomow (indeks 1..10, 0 = brak). Litera na mapie: 'a' + (rodzaj-1)
;  Maska wiazan: bity 0..3 = wiazanie pojedyncze G,P,D,L
;                bity 4..7 = wiazanie podwojne  G,P,D,L
; -----------------------------------------------------------------------------
;                  -   a    b    c    d    e    f    g    h    i    j
;                      H-   -H   H|   |H  -O-  O=   =O  =C=  +C+  -N-
kind_elem:      db 0, 0,   0,   0,   0,   2,   2,   2,   1,   1,   3
kind_bonds:     db 0, 02h, 08h, 04h, 01h, 0Ah, 20h, 80h, 0A0h,0Fh, 0Eh

elem_base:      db 16, 24, 32, 40       ; poczatek rampy koloru: H, C, O, N
elem_lettercol: db 54, 12, 12, 12       ; kolor litery na kuli

; -----------------------------------------------------------------------------
;  Mini-czcionka 4x5 (bit 3 = lewy piksel): H, C, O, N, A, B
; -----------------------------------------------------------------------------
tiny_font:
        db 09h,09h,0Fh,09h,09h          ; H
        db 07h,08h,08h,08h,07h          ; C
        db 06h,09h,09h,09h,06h          ; O
        db 09h,0Dh,0Bh,09h,09h          ; N
        db 06h,09h,0Fh,09h,09h          ; A
        db 0Eh,09h,0Eh,09h,0Eh          ; B

; -----------------------------------------------------------------------------
;  Wypustki wiazan: dla kazdego z 8 bitow maski 4 prostokaty (x,y,w,h,kolor).
;  Prostokat o wysokosci 0 jest pomijany.
; -----------------------------------------------------------------------------
bond_rects:
        db  7, 0,2,5,48,   8, 0,1,5,49,   0,0,0,0,0,   0,0,0,0,0   ; - gora
        db 11, 7,5,2,48,  11, 8,5,1,49,   0,0,0,0,0,   0,0,0,0,0   ; - prawo
        db  7,11,2,5,48,   8,11,1,5,49,   0,0,0,0,0,   0,0,0,0,0   ; - dol
        db  0, 7,5,2,48,   0, 8,5,1,49,   0,0,0,0,0,   0,0,0,0,0   ; - lewo
        db  5, 0,2,5,48,   6, 0,1,5,49,   9, 0,2,5,48, 10, 0,1,5,49 ; = gora
        db 11, 5,5,2,48,  11, 6,5,1,49,  11, 9,5,2,48, 11,10,5,1,49 ; = prawo
        db  5,11,2,5,48,   6,11,1,5,49,   9,11,2,5,48, 10,11,1,5,49 ; = dol
        db  0, 5,5,2,48,   0, 6,5,1,49,   0, 9,5,2,48,  0,10,5,1,49 ; = lewo

; -----------------------------------------------------------------------------
;  Plytki: listy prostokatow (x,y,w,h,kolor), koniec = 0FFh
; -----------------------------------------------------------------------------
floor0_rects:
        db  0, 0,16,16, 2
        db  0,15,16, 1, 4
        db 15, 0, 1,16, 4
        db  0, 0,15, 1, 3
        db  3, 4, 1, 1, 3
        db 11,10, 1, 1, 3
        db 0FFh
floor1_rects:
        db  0, 0,16,16, 3
        db  0,15,16, 1, 4
        db 15, 0, 1,16, 4
        db  0, 0,15, 1, 2
        db 10, 3, 1, 1, 2
        db  4,11, 1, 1, 2
        db 0FFh
wall_rects:
        db  0, 0,16,16, 6
        db  0, 7,16, 1, 7               ; fugi poziome
        db  0,15,16, 1, 7
        db 11, 0, 1, 7, 7               ; fugi pionowe (cegly przesuniete)
        db  4, 8, 1, 7, 7
        db  0, 0,11, 1, 5               ; jasne krawedzie cegiel
        db 12, 0, 4, 1, 5
        db  0, 8, 4, 1, 5
        db  5, 8,11, 1, 5
        db  0, 1, 1, 6, 5
        db 12, 1, 1, 6, 5
        db  5, 9, 1, 6, 5
        db  0, 6,11, 1, 7               ; ciemne dolne krawedzie
        db 12, 6, 4, 1, 7
        db  0,14, 4, 1, 7
        db  5,14,11, 1, 7
        db 0FFh

; -----------------------------------------------------------------------------
; gen_sprites - generuje wszystkie grafiki do buforow w pamieci (BSS)
; -----------------------------------------------------------------------------
gen_sprites:
        push    es
        push    ds
        pop     es
        call    gen_atoms
        call    gen_tiles
        call    gen_portal_map
        pop     es
        ret

; -----------------------------------------------------------------------------
; spr_rect - prostokat w sprite 16x16 pod adresem [spr_base]
;   BX = x, DX = y, CX = w, SI = h, AL = kolor  (ES = DS)
; -----------------------------------------------------------------------------
spr_rect:
        pusha
        test    si, si
        jz      .done
        test    cx, cx
        jz      .done
        mov     di, dx
        shl     di, 4
        add     di, bx
        add     di, [spr_base]
.row:
        push    di
        push    cx
        rep     stosb
        pop     cx
        pop     di
        add     di, 16
        dec     si
        jnz     .row
.done:
        popa
        ret

; -----------------------------------------------------------------------------
; spr_rect_list - rysuje liste prostokatow (SI) do sprite'a [spr_base]
; -----------------------------------------------------------------------------
spr_rect_list:
        pusha
        mov     bp, si
.next:
        cmp     byte [bp], 0FFh
        je      .done
        movzx   bx, byte [bp]
        movzx   dx, byte [bp+1]
        movzx   cx, byte [bp+2]
        movzx   si, byte [bp+3]
        mov     al, [bp+4]
        call    spr_rect
        add     bp, 5
        jmp     .next
.done:
        popa
        ret

; -----------------------------------------------------------------------------
; gen_atoms - kula 3D z oswietleniem z lewej-gory, wypustki wiazan, litera
; -----------------------------------------------------------------------------
gen_atoms:
        mov     byte [ga_kind], 1
.kind:
        movzx   bx, byte [ga_kind]
        mov     ax, bx
        shl     ax, 8
        add     ax, atom_spr
        mov     [spr_base], ax
        mov     di, ax                  ; wyczysc sprite (0 = przezroczysty)
        mov     cx, 256
        xor     al, al
        rep     stosb

        ; --- wypustki wiazan (pod kula) ---
        mov     al, [kind_bonds+bx]
        mov     [ga_bonds], al
        mov     si, bond_rects
        mov     byte [ga_bit], 8
.bit:
        shr     byte [ga_bonds], 1
        jnc     .nobit
        mov     bp, si
        mov     byte [ga_cnt], 4
.rect:
        push    si
        movzx   bx, byte [bp]
        movzx   dx, byte [bp+1]
        movzx   cx, byte [bp+2]
        movzx   si, byte [bp+3]
        mov     al, [bp+4]
        call    spr_rect
        pop     si
        add     bp, 5
        dec     byte [ga_cnt]
        jnz     .rect
.nobit:
        add     si, 20
        dec     byte [ga_bit]
        jnz     .bit

        ; --- kula: wspolrzedne podwojone X = 2px-15, Y = 2py-15 ---
        movzx   bx, byte [ga_kind]
        movzx   bx, byte [kind_elem+bx]
        mov     al, [elem_base+bx]
        mov     [ga_base], al
        mov     di, [spr_base]
        mov     word [ga_py], 0
.sy:
        mov     word [ga_px], 0
.sx:
        mov     ax, [ga_px]
        shl     ax, 1
        sub     ax, 15
        mov     [ga_X], ax
        mov     ax, [ga_py]
        shl     ax, 1
        sub     ax, 15
        mov     [ga_Y], ax
        mov     ax, [ga_X]
        imul    ax
        mov     cx, ax
        mov     ax, [ga_Y]
        imul    ax
        add     cx, ax                  ; CX = X^2 + Y^2
        cmp     cx, 125
        ja      .next                   ; poza kula
        mov     ax, [ga_X]
        add     ax, 5
        imul    ax
        mov     bx, ax
        mov     ax, [ga_Y]
        add     ax, 5
        imul    ax
        add     ax, bx                  ; odleglosc^2 od blasku
        xor     dx, dx
        mov     bx, 40
        div     bx
        mov     dx, 7
        sub     dx, ax                  ; jasnosc 7..0
        cmp     cx, 88
        jbe     .norim
        sub     dx, 2                   ; ciemniejszy brzeg kuli
.norim:
        cmp     dx, 0
        jge     .c1
        xor     dx, dx
.c1:
        cmp     dx, 7
        jle     .c2
        mov     dx, 7
.c2:
        add     dl, [ga_base]
        mov     [di], dl
.next:
        inc     di
        inc     word [ga_px]
        cmp     word [ga_px], 16
        jb      .sx
        inc     word [ga_py]
        cmp     word [ga_py], 16
        jb      .sy

        ; --- symbol pierwiastka ---
        movzx   bx, byte [ga_kind]
        movzx   bx, byte [kind_elem+bx]
        mov     al, bl
        mov     ah, [elem_lettercol+bx]
        mov     di, [spr_base]
        add     di, 6*16+6
        mov     bp, 16
        call    tiny_glyph

        inc     byte [ga_kind]
        cmp     byte [ga_kind], NUM_KINDS+1
        jb      .kind
        ret

; -----------------------------------------------------------------------------
; gen_tiles - podloga (2 warianty), sciana z cegiel, membrana (siateczka)
; -----------------------------------------------------------------------------
gen_tiles:
        mov     word [spr_base], tile_floor0
        mov     si, floor0_rects
        call    spr_rect_list
        mov     word [spr_base], tile_floor1
        mov     si, floor1_rects
        call    spr_rect_list
        mov     word [spr_base], tile_wall
        mov     si, wall_rects
        call    spr_rect_list
        ; membrana = podloga + ukosna siateczka
        mov     word [spr_base], tile_membrane
        mov     si, floor0_rects
        call    spr_rect_list
        mov     di, tile_membrane
        xor     dx, dx                  ; DL = px, DH = py
.m:
        mov     al, dl
        add     al, dh
        and     al, 3
        jnz     .m2
        mov     byte [di], 8
        jmp     .mn
.m2:
        mov     al, dl
        sub     al, dh
        and     al, 3
        jnz     .mn
        mov     byte [di], 9
.mn:
        inc     di
        inc     dl
        cmp     dl, 16
        jb      .m
        xor     dl, dl
        inc     dh
        cmp     dh, 16
        jb      .m
        ret

; -----------------------------------------------------------------------------
; gen_portal_map - mapa pierscieni portalu: 0 = przezroczysty, 1..8 = pierscien
; -----------------------------------------------------------------------------
gen_portal_map:
        mov     di, portal_map
        mov     word [ga_py], 0
.y:
        mov     word [ga_px], 0
.x:
        mov     ax, [ga_px]
        shl     ax, 1
        sub     ax, 15
        imul    ax
        mov     cx, ax
        mov     ax, [ga_py]
        shl     ax, 1
        sub     ax, 15
        imul    ax
        add     ax, cx
        xor     bl, bl
        cmp     ax, 225
        ja      .store
        xor     dx, dx
        mov     cx, 29
        div     cx
        inc     al
        mov     bl, al
.store:
        mov     [di], bl
        inc     di
        inc     word [ga_px]
        cmp     word [ga_px], 16
        jb      .x
        inc     word [ga_py]
        cmp     word [ga_py], 16
        jb      .y
        ret

; -----------------------------------------------------------------------------
; tiny_glyph - znak 4x5: AL = numer glifu, AH = kolor, ES:DI = lewy-gorny rog,
;              BP = szerokosc wiersza docelowego (16 dla sprite'a, 320 ekran)
; -----------------------------------------------------------------------------
tiny_glyph:
        pusha
        movzx   si, al
        mov     bx, si
        shl     si, 2
        add     si, bx
        add     si, tiny_font
        mov     cx, 5
.row:
        mov     bl, [si]
        inc     si
        push    di
        mov     dx, 4
.px:
        test    bl, 8
        jz      .skip
        mov     [es:di], ah
.skip:
        shl     bl, 1
        inc     di
        dec     dx
        jnz     .px
        pop     di
        add     di, bp
        loop    .row
        popa
        ret

; -----------------------------------------------------------------------------
; blit_opaque - kopiuje sprite 16x16 (SI) na ES:DI
; -----------------------------------------------------------------------------
blit_opaque:
        push    cx
        push    dx
        push    si
        push    di
        mov     dx, 16
.row:
        mov     cx, 4
        rep     movsd
        add     di, SCR_W-16
        dec     dx
        jnz     .row
        pop     di
        pop     si
        pop     dx
        pop     cx
        ret

; -----------------------------------------------------------------------------
; blit_trans - sprite 16x16 (SI) na ES:DI, kolor 0 = przezroczysty
; -----------------------------------------------------------------------------
blit_trans:
        push    ax
        push    cx
        push    dx
        push    si
        push    di
        mov     dx, 16
.row:
        mov     cx, 16
.px:
        lodsb
        test    al, al
        jz      .skip
        mov     [es:di], al
.skip:
        inc     di
        loop    .px
        add     di, SCR_W-16
        dec     dx
        jnz     .row
        pop     di
        pop     si
        pop     dx
        pop     cx
        pop     ax
        ret

; -----------------------------------------------------------------------------
; draw_tile - BX = x, DX = y, SI = sprite (nieprzezroczysty)
; -----------------------------------------------------------------------------
draw_tile:
        push    di
        call    scr_offset
        call    blit_opaque
        pop     di
        ret

; -----------------------------------------------------------------------------
; draw_atom_px - AL = rodzaj atomu, BX = x, DX = y (piksele)
; -----------------------------------------------------------------------------
draw_atom_px:
        push    si
        push    di
        movzx   si, al
        shl     si, 8
        add     si, atom_spr
        call    scr_offset
        call    blit_trans
        pop     di
        pop     si
        ret

; -----------------------------------------------------------------------------
; draw_portal - wirujacy portal: BX = x, DX = y, AL = baza koloru (56 / 64),
;               AH = faza animacji, CL = numer glifu litery (4 = A, 5 = B)
; -----------------------------------------------------------------------------
draw_portal:
        pusha
        call    scr_offset
        push    di
        mov     si, portal_map
        mov     dx, 16
.row:
        push    cx
        mov     cx, 16
.px:
        mov     bl, [si]
        inc     si
        test    bl, bl
        jz      .skip
        add     bl, ah
        and     bl, 7
        add     bl, al
        mov     [es:di], bl
.skip:
        inc     di
        loop    .px
        pop     cx
        add     di, SCR_W-16
        dec     dx
        jnz     .row
        pop     di
        add     di, 5*SCR_W+6
        mov     al, cl
        mov     bp, SCR_W
        push    di
        add     di, SCR_W+1
        xor     ah, ah                  ; czarny cien litery
        call    tiny_glyph
        pop     di
        mov     ah, 12                  ; biala litera A/B
        call    tiny_glyph
        popa
        ret

; -----------------------------------------------------------------------------
; draw_cursor - narozniki kursora 16x16: BX = x, DX = y, AL = kolor
; -----------------------------------------------------------------------------
draw_cursor:
        pusha
        mov     si, 2
        mov     cx, 5
        call    fill_rect               ; lewy-gorny poziomo
        add     bx, 11
        call    fill_rect               ; prawy-gorny poziomo
        add     dx, 14
        call    fill_rect               ; prawy-dolny poziomo
        sub     bx, 11
        call    fill_rect               ; lewy-dolny poziomo
        sub     dx, 14
        mov     si, 5
        mov     cx, 2
        call    fill_rect               ; lewy-gorny pionowo
        add     bx, 14
        call    fill_rect               ; prawy-gorny pionowo
        add     dx, 11
        call    fill_rect               ; prawy-dolny pionowo
        sub     bx, 14
        call    fill_rect               ; lewy-dolny pionowo
        popa
        ret

; -----------------------------------------------------------------------------
;  Bufory grafik (BSS)
; -----------------------------------------------------------------------------
section .bss
atom_spr        resb 256*(NUM_KINDS+1)
tile_floor0     resb 256
tile_floor1     resb 256
tile_wall       resb 256
tile_membrane   resb 256
portal_map      resb 256
spr_base        resw 1
ga_kind         resb 1
ga_bonds        resb 1
ga_bit          resb 1
ga_cnt          resb 1
ga_base         resb 1
ga_px           resw 1
ga_py           resw 1
ga_X            resw 1
ga_Y            resw 1
section .text
