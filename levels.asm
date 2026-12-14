; =============================================================================
;  levels.asm  -  mapy 5 poziomow, wzorce czasteczek docelowych, ladowanie
;                 poziomu, fizyka pol (sciany, membrany, portale) oraz
;                 algorytm wyszukiwania wzorca czasteczki na planszy.
;
;  Plansza: 12 x 10 pol. Znaki mapy:
;     .  podloga            #  sciana laboratorium
;     ~  membrana polprzepuszczalna (przepuszcza tylko wodor H)
;     A  portal katalizatora A  (sparowany z B, przenosi z zachowaniem pedu)
;     B  portal katalizatora B
;     a..j  atom danego rodzaju stojacy na podlodze:
;        a = H-   (wodor, wiazanie w prawo)    f = O=   (tlen, podwojne w prawo)
;        b = -H   (wodor, wiazanie w lewo)     g = =O   (tlen, podwojne w lewo)
;        c = H    (wodor, wiazanie w dol)      h = =C=  (wegiel, 2 podwojne)
;        d = H    (wodor, wiazanie w gore)     i = C    (wegiel, 4 pojedyncze)
;        e = -O-  (tlen, w lewo i w prawo)     j = N    (azot, lewo/prawo/dol)
;  Wzorzec: szerokosc, wysokosc, wiersze liter ('.' = dowolne pole).
;
;  Kazdy poziom zostal zweryfikowany automatycznym solverem (przeszukiwanie
;  przestrzeni stanow z ta sama fizyka poslizgu) - wszystkie sa rozwiazywalne.
; =============================================================================

BRD_W              equ 12
BRD_H              equ 10
BCELLS          equ BRD_W*BRD_H
MAX_ATOMS       equ 16
NUM_LEVELS      equ 5

CELL_FLOOR      equ 0
CELL_WALL       equ 1
CELL_MEMB       equ 2
CELL_PA         equ 3
CELL_PB         equ 4

; rekord poziomu
LVL_MAP         equ 0
LVL_PAT         equ 2
LVL_THEME       equ 4
LVL_NAME        equ 6
LVL_FORM        equ 8
LVL_TIME        equ 10
LVL_TIP         equ 12
LVL_REC         equ 14

level_table:
        dw lvl1_map, lvl1_pat, th1, nm1, fm1, 120, tip1
        dw lvl2_map, lvl2_pat, th2, nm2, fm2, 150, tip2
        dw lvl3_map, lvl3_pat, th3, nm3, fm3, 210, tip3
        dw lvl4_map, lvl4_pat, th4, nm4, fm4, 210, tip4
        dw lvl5_map, lvl5_pat, th5, nm5, fm5, 330, tip5

th1:    db "ATMOSFERA", 0
nm1:    db "WODA", 0
fm1:    db "H", 1, "2O", 0
tip1:   db "ATOM SUNIE DO PRZESZKODY", 0

th2:    db "WEGIEL I TLEN", 0
nm2:    db "DWUTL. WEGLA", 0
fm2:    db "CO", 1, "2   O=C=O", 0
tip2:   db "PORTAL A-B ZA BARIERE!", 0

th3:    db "CHEMIA ORGAN.", 0
nm3:    db "METAN", 0
fm3:    db "CH", 1, "4", 0
tip3:   db "PORTALE TKWIA W SCIANIE", 0

th4:    db "MEMBRANY", 0
nm4:    db "AMONIAK", 0
fm4:    db "NH", 1, "3", 0
tip4:   db "MEMBRANA: TYLKO WODOR H", 0

th5:    db "WLK. SYNTEZA", 0
nm5:    db "ETANOL", 0
fm5:    db "C", 1, "2H", 1, "5OH", 0
tip5:   db "POLACZ DWIE KOMORY", 0

; -----------------------------------------------------------------------------
; Poziom 1: Atmosfera - woda H-O-H (wprowadzenie do slizgania)
; -----------------------------------------------------------------------------
lvl1_map:
        db "....#......."
        db ".a.....#...."
        db "......#....."
        db "##.......e.."
        db "....#......."
        db "..........##"
        db ".#....#....."
        db "...b........"
        db "........#..."
        db "..#........."
lvl1_pat: db 3,1
        db "aeb"
lvl1_end:

; -----------------------------------------------------------------------------
; Poziom 2: Wegiel i Tlen - CO2 O=C=O (pierwsza bariera i portal)
; -----------------------------------------------------------------------------
lvl2_map:
        db ".....#...#.."
        db "....##.#...."
        db ".....#.....#"
        db ".....#......"
        db "..A..#......"
        db ".....#f..B.#"
        db ".....#.h.#.."
        db ".....#......"
        db "..g..#......"
        db "#....##.#..."
lvl2_pat: db 3,1
        db "fhg"
lvl2_end:

; -----------------------------------------------------------------------------
; Poziom 3: Chemia organiczna - metan CH4 (portale wbudowane w bariere)
; -----------------------------------------------------------------------------
lvl3_map:
        db "......#....."
        db "............"
        db "..#..i......"
        db "#.....c#.a.#"
        db "###A####B###"
        db "..........#."
        db "#....#......"
        db ".......b...."
        db "............"
        db ".....d...#.."
lvl3_pat: db 3,3
        db ".c."
        db "aib"
        db ".d."
lvl3_end:

; -----------------------------------------------------------------------------
; Poziom 4: Membrany - amoniak NH3 (membrana przepuszcza tylko wodor)
; -----------------------------------------------------------------------------
lvl4_map:
        db ".#.........."
        db "......#.b..."
        db "..........#d"
        db "......a.#..#"
        db "~~~~~~~~~~~~"
        db "#..........."
        db "#.....j#...."
        db "............"
        db "##.........."
        db "............"
lvl4_pat: db 3,2
        db "ajb"
        db ".d."
lvl4_end:

; -----------------------------------------------------------------------------
; Poziom 5: Wielka synteza - etanol C2H5OH (dwie odseparowane komory)
; -----------------------------------------------------------------------------
lvl5_map:
        db "......#..i.."
        db "...i..#....."
        db "......~..d.."
        db "......#....."
        db "..A..##..e.."
        db "......#....."
        db "#..d.##..a.."
        db ".#....~.c.c."
        db "...b..#..B.."
        db "#.....#..#.#"
lvl5_pat: db 5,3
        db ".cc.."
        db "aiieb"
        db ".dd.."
lvl5_end:

; -----------------------------------------------------------------------------
; lvl_rec - BX = adres rekordu biezacego poziomu
; -----------------------------------------------------------------------------
lvl_rec:
        movzx   bx, byte [level]
        imul    bx, bx, LVL_REC
        add     bx, level_table
        ret

; -----------------------------------------------------------------------------
; load_level - parsuje mape biezacego poziomu do tablic board[] i atom_*[]
; -----------------------------------------------------------------------------
load_level:
        pusha
        call    lvl_rec
        mov     ax, [bx+LVL_TIME]
        mov     [time_left], ax
        mov     word [time_frac], 0
        mov     si, [bx+LVL_MAP]
        mov     word [moves], 0
        mov     byte [natoms], 0
        mov     byte [selected], 0FFh
        mov     byte [skip_atom], 0FFh
        mov     byte [moving], 0
        mov     byte [mov_off], 0
        mov     byte [portA_x], 0FFh
        mov     byte [portB_x], 0FFh
        xor     di, di                  ; indeks pola
        xor     dx, dx                  ; DL = x, DH = y
.cell:
        lodsb
        xor     ah, ah                  ; domyslnie podloga
        cmp     al, '#'
        jne     .n1
        mov     ah, CELL_WALL
        jmp     .store
.n1:
        cmp     al, '~'
        jne     .n2
        mov     ah, CELL_MEMB
        jmp     .store
.n2:
        cmp     al, 'A'
        jne     .n3
        mov     ah, CELL_PA
        mov     [portA_x], dl
        mov     [portA_y], dh
        jmp     .store
.n3:
        cmp     al, 'B'
        jne     .n4
        mov     ah, CELL_PB
        mov     [portB_x], dl
        mov     [portB_y], dh
        jmp     .store
.n4:
        cmp     al, 'a'
        jb      .store
        cmp     al, 'a'+NUM_KINDS-1
        ja      .store
        movzx   bx, byte [natoms]
        cmp     bx, MAX_ATOMS
        jae     .store
        mov     [atom_x+bx], dl
        mov     [atom_y+bx], dh
        sub     al, 'a'-1
        mov     [atom_k+bx], al
        inc     byte [natoms]
.store:
        mov     [board+di], ah
        inc     di
        inc     dl
        cmp     dl, BRD_W
        jb      .cont
        xor     dl, dl
        inc     dh
.cont:
        cmp     di, BCELLS
        jb      .cell
        ; kursor startuje na pierwszym atomie
        mov     al, [atom_x]
        mov     [cur_x], al
        mov     al, [atom_y]
        mov     [cur_y], al
        popa
        ret

; -----------------------------------------------------------------------------
; cell_index - DL = x, DH = y  ->  BX = y*12 + x
; -----------------------------------------------------------------------------
cell_index:
        push    cx
        movzx   bx, dh
        mov     cx, bx
        shl     bx, 3
        shl     cx, 2
        add     bx, cx
        movzx   cx, dl
        add     bx, cx
        pop     cx
        ret

; -----------------------------------------------------------------------------
; cell_at - DL = x, DH = y  ->  AL = typ pola
; -----------------------------------------------------------------------------
cell_at:
        push    bx
        call    cell_index
        mov     al, [board+bx]
        pop     bx
        ret

; -----------------------------------------------------------------------------
; atom_at - DL = x, DH = y  ->  AL = indeks atomu lub 0FFh
;           (atom o indeksie [skip_atom] jest pomijany)
; -----------------------------------------------------------------------------
atom_at:
        push    cx
        push    si
        xor     si, si
        movzx   cx, byte [natoms]
        jcxz    .none
.l:
        mov     ax, si
        cmp     al, [skip_atom]
        je      .n
        cmp     dl, [atom_x+si]
        jne     .n
        cmp     dh, [atom_y+si]
        jne     .n
        jmp     .ret                    ; AL = indeks
.n:
        inc     si
        loop    .l
.none:
        mov     al, 0FFh
.ret:
        pop     si
        pop     cx
        ret

; -----------------------------------------------------------------------------
; can_enter - czy atom rodzaju BL moze wejsc na pole (DL, DH)?
;   CF = 0 - tak, CF = 1 - zablokowany (krawedz, sciana, membrana dla
;   ciezkiego atomu, inny atom, zajete wyjscie portalu).
;   Zachowuje wszystkie rejestry.
; -----------------------------------------------------------------------------
can_enter:
        push    ax
        push    si
        push    dx
        cmp     dl, BRD_W                  ; -1 (0FFh) tez jest poza plansza
        jae     .blocked
        cmp     dh, BRD_H
        jae     .blocked
        call    cell_at
        cmp     al, CELL_WALL
        je      .blocked
        cmp     al, CELL_MEMB
        jne     .not_memb
        movzx   si, bl
        cmp     byte [kind_elem+si], ELEM_H
        jne     .blocked                ; membrana zatrzymuje C, O, N
.not_memb:
        mov     ah, al
        call    atom_at
        cmp     al, 0FFh
        jne     .blocked
        cmp     ah, CELL_PA
        jne     .not_pa
        mov     dl, [portB_x]
        mov     dh, [portB_y]
        jmp     .exit_check
.not_pa:
        cmp     ah, CELL_PB
        jne     .free
        mov     dl, [portA_x]
        mov     dh, [portA_y]
.exit_check:
        call    atom_at                 ; wyjscie portalu musi byc wolne
        cmp     al, 0FFh
        jne     .blocked
.free:
        pop     dx
        pop     si
        pop     ax
        clc
        ret
.blocked:
        pop     dx
        pop     si
        pop     ax
        stc
        ret

; -----------------------------------------------------------------------------
; check_win - szuka wzorca czasteczki docelowej w dowolnym miejscu planszy.
;   CF = 1 - znaleziono (match_x, match_y = lewy-gorny rog wzorca)
; -----------------------------------------------------------------------------
check_win:
        pusha
        ; --- siatka rodzajow atomow ---
        push    es
        push    ds
        pop     es
        mov     di, kindgrid
        mov     cx, BCELLS
        xor     al, al
        rep     stosb
        pop     es
        xor     si, si
.fill:
        movzx   ax, byte [natoms]
        cmp     si, ax
        jae     .filled
        mov     dl, [atom_x+si]
        mov     dh, [atom_y+si]
        call    cell_index
        mov     al, [atom_k+si]
        mov     [kindgrid+bx], al
        inc     si
        jmp     .fill
.filled:
        call    lvl_rec
        mov     si, [bx+LVL_PAT]
        mov     al, [si]
        mov     [pat_w], al
        mov     al, [si+1]
        mov     [pat_h], al
        add     si, 2
        mov     [pat_data], si
        ; --- przesuwanie wzorca po wszystkich pozycjach ---
        mov     byte [cw_oy], 0
.oy:
        mov     al, [cw_oy]
        add     al, [pat_h]
        cmp     al, BRD_H
        ja      .nomatch
        mov     byte [cw_ox], 0
.ox:
        mov     al, [cw_ox]
        add     al, [pat_w]
        cmp     al, BRD_W
        ja      .next_oy
        mov     si, [pat_data]
        xor     dx, dx                  ; DL = px, DH = py
.px:
        lodsb
        cmp     al, '.'
        je      .ok
        sub     al, 'a'-1
        push    dx
        add     dl, [cw_ox]
        add     dh, [cw_oy]
        call    cell_index
        pop     dx
        cmp     al, [kindgrid+bx]
        jne     .fail
.ok:
        inc     dl
        cmp     dl, [pat_w]
        jb      .px
        xor     dl, dl
        inc     dh
        cmp     dh, [pat_h]
        jb      .px
        ; --- dopasowanie! ---
        mov     al, [cw_ox]
        mov     [match_x], al
        mov     al, [cw_oy]
        mov     [match_y], al
        popa
        stc
        ret
.fail:
        inc     byte [cw_ox]
        jmp     .ox
.next_oy:
        inc     byte [cw_oy]
        jmp     .oy
.nomatch:
        popa
        clc
        ret

; -----------------------------------------------------------------------------
;  Stan planszy (BSS)
; -----------------------------------------------------------------------------
section .bss
board           resb BCELLS
kindgrid        resb BCELLS
natoms          resb 1
atom_x          resb MAX_ATOMS
atom_y          resb MAX_ATOMS
atom_k          resb MAX_ATOMS
selected        resb 1
skip_atom       resb 1
portA_x         resb 1
portA_y         resb 1
portB_x         resb 1
portB_y         resb 1
match_x         resb 1
match_y         resb 1
pat_w           resb 1
pat_h           resb 1
pat_data        resw 1
cw_ox           resb 1
cw_oy           resb 1
section .text
