; =============================================================================
;  vga.asm  -  VGA Mode 13h (320x200x256): tryb graficzny, paleta, bufory
;              ekranu, prymitywy graficzne oraz wlasna czcionka bitmapowa 8x8.
;
;  Konwencja: wszystkie procedury rysujace pisza do segmentu wskazanego przez
;  ES (bufor tylny lub bufor tla). DS zawsze = CS (model .COM).
; =============================================================================

SCR_W           equ 320
SCR_H           equ 200
VGA_SEG         equ 0A000h
BUF_DWORDS      equ 16000               ; 64000 bajtow / 4

; -----------------------------------------------------------------------------
; vga_init - wlacza tryb 13h i laduje palete gry
; -----------------------------------------------------------------------------
vga_init:
        mov     ax, 0013h
        int     10h
        call    pal_init
        ret

; -----------------------------------------------------------------------------
; vga_text_mode - powrot do trybu tekstowego 80x25 (przy wyjsciu do DOS)
; -----------------------------------------------------------------------------
vga_text_mode:
        mov     ax, 0003h
        int     10h
        ret

; -----------------------------------------------------------------------------
; pal_set - ustawia jeden kolor DAC
;   AL = indeks, BL = R, BH = G, CL = B   (skladowe 0..63)
; -----------------------------------------------------------------------------
pal_set:
        push    ax
        push    dx
        mov     dx, 3C8h
        out     dx, al
        inc     dx
        mov     al, bl
        out     dx, al
        mov     al, bh
        out     dx, al
        mov     al, cl
        out     dx, al
        pop     dx
        pop     ax
        ret

; -----------------------------------------------------------------------------
; pal_init - laduje palete z tablicy rampek kolorow.
;   Wpis (8 bajtow): start, liczba, R0,G0,B0, R1,G1,B1
;   Kolory w rampie sa interpolowane liniowo. Liczba = 0 konczy tablice.
; -----------------------------------------------------------------------------
pal_init:
        mov     si, palette_table
.entry:
        cmp     byte [si+1], 0
        je      .done
        xor     di, di                  ; DI = numer koloru w rampie
.color:
        mov     ax, di
        add     al, [si]
        mov     dx, 3C8h
        out     dx, al
        inc     dx                      ; 3C9h - dane
        xor     bx, bx                  ; BX = kanal 0..2
.chan:
        mov     al, [si+bx+5]
        sub     al, [si+bx+2]
        cbw                             ; AX = roznica (ze znakiem)
        push    dx
        imul    di                      ; DX:AX = roznica * i
        mov     cl, [si+1]
        xor     ch, ch
        dec     cx
        jz      .single
        idiv    cx                      ; AX = roznica * i / (n-1)
        jmp     .add
.single:
        xor     ax, ax
.add:
        add     al, [si+bx+2]
        pop     dx
        out     dx, al
        inc     bx
        cmp     bx, 3
        jb      .chan
        inc     di
        mov     al, [si+1]
        xor     ah, ah
        cmp     di, ax
        jb      .color
        add     si, 8
        jmp     .entry
.done:
        ret

; -----------------------------------------------------------------------------
; wait_vretrace - czeka na poczatek powrotu pionowego (port 3DAh, bit 3)
; -----------------------------------------------------------------------------
wait_vretrace:
        push    ax
        push    dx
        mov     dx, 3DAh
.in_retrace:
        in      al, dx
        test    al, 8
        jnz     .in_retrace
.no_retrace:
        in      al, dx
        test    al, 8
        jz      .no_retrace
        pop     dx
        pop     ax
        ret

; -----------------------------------------------------------------------------
; es_back / es_bg - ustawiaja ES na odpowiedni bufor
; -----------------------------------------------------------------------------
es_back:
        push    ax
        mov     ax, [seg_back]
        mov     es, ax
        pop     ax
        ret

es_bg:
        push    ax
        mov     ax, [seg_bg]
        mov     es, ax
        pop     ax
        ret

; -----------------------------------------------------------------------------
; clear_es - wypelnia caly bufor ES kolorem AL (rep stosd)
; -----------------------------------------------------------------------------
clear_es:
        push    eax
        push    cx
        push    di
        mov     ah, al
        push    ax
        shl     eax, 16
        pop     ax
        xor     di, di
        mov     cx, BUF_DWORDS
        rep     stosd
        pop     di
        pop     cx
        pop     eax
        ret

; -----------------------------------------------------------------------------
; copy_bg_to_back - kopiuje statyczne tlo do bufora tylnego (rep movsd)
; -----------------------------------------------------------------------------
copy_bg_to_back:
        push    ds
        push    es
        push    si
        push    di
        push    cx
        push    ax
        mov     ax, [seg_back]
        mov     es, ax
        mov     ax, [seg_bg]
        mov     ds, ax
        xor     si, si
        xor     di, di
        mov     cx, BUF_DWORDS
        rep     movsd
        pop     ax
        pop     cx
        pop     di
        pop     si
        pop     es
        pop     ds
        ret

; -----------------------------------------------------------------------------
; flip - czeka na powrot pionowy i kopiuje bufor tylny do pamieci VGA
; -----------------------------------------------------------------------------
flip:
        push    ds
        push    es
        push    si
        push    di
        push    cx
        push    ax
        mov     ax, [seg_back]
        call    wait_vretrace
        mov     ds, ax
        mov     ax, VGA_SEG
        mov     es, ax
        xor     si, si
        xor     di, di
        mov     cx, BUF_DWORDS
        rep     movsd
        pop     ax
        pop     cx
        pop     di
        pop     si
        pop     es
        pop     ds
        ret

; -----------------------------------------------------------------------------
; scr_offset - DI = DX*320 + BX
; -----------------------------------------------------------------------------
scr_offset:
        push    dx
        mov     di, dx
        shl     di, 6
        shl     dx, 8
        add     di, dx
        add     di, bx
        pop     dx
        ret

; -----------------------------------------------------------------------------
; fill_rect - wypelniony prostokat
;   BX = x, DX = y, CX = szerokosc, SI = wysokosc, AL = kolor
; -----------------------------------------------------------------------------
fill_rect:
        pusha
        test    si, si
        jz      .done
        test    cx, cx
        jz      .done
        call    scr_offset
.row:
        push    di
        push    cx
        rep     stosb
        pop     cx
        pop     di
        add     di, SCR_W
        dec     si
        jnz     .row
.done:
        popa
        ret

; -----------------------------------------------------------------------------
; rect_outline - ramka prostokata o grubosci 1 piksela
;   BX = x, DX = y, CX = szerokosc, SI = wysokosc, AL = kolor
; -----------------------------------------------------------------------------
rect_outline:
        pusha
        mov     bp, si                  ; BP = wysokosc
        mov     si, 1
        call    fill_rect               ; gora
        push    dx
        add     dx, bp
        dec     dx
        call    fill_rect               ; dol
        pop     dx
        mov     si, bp
        push    cx
        mov     cx, 1
        call    fill_rect               ; lewa
        pop     cx
        add     bx, cx
        dec     bx
        mov     cx, 1
        call    fill_rect               ; prawa
        popa
        ret

; -----------------------------------------------------------------------------
; bevel_box - panel z wypelnieniem i podwojna ramka
;   BX,DX,CX,SI = prostokat, AL = wypelnienie, AH = kolor ramki
; -----------------------------------------------------------------------------
bevel_box:
        pusha
        call    fill_rect
        mov     al, ah
        call    rect_outline
        inc     bx
        inc     dx
        sub     cx, 2
        sub     si, 2
        mov     al, 0
        call    rect_outline
        popa
        ret

; -----------------------------------------------------------------------------
; font_ptr - AL = znak ASCII -> SI = adres glifu 8x8 (male litery -> duze,
;            znaki spoza zakresu 32..90 -> spacja)
; -----------------------------------------------------------------------------
font_ptr:
        cmp     al, 'a'
        jb      .nolow
        cmp     al, 'z'
        ja      .nolow
        sub     al, 32
.nolow:
        cmp     al, 32
        jb      .blank
        cmp     al, 90
        jbe     .ok
.blank:
        mov     al, 32
.ok:
        sub     al, 32
        movzx   si, al
        shl     si, 3
        add     si, font8x8
        ret

; -----------------------------------------------------------------------------
; draw_char - rysuje znak 8x8 (bez tla)
;   AL = znak, AH = kolor, BX = x, DX = y
; -----------------------------------------------------------------------------
draw_char:
        pusha
        call    font_ptr
        call    scr_offset
        mov     dl, ah
        mov     bp, 8
.row:
        mov     al, [si]
        inc     si
        push    di
        mov     cx, 8
.px:
        shr     al, 1
        jnc     .skip
        mov     [es:di], dl
.skip:
        inc     di
        loop    .px
        pop     di
        add     di, SCR_W
        dec     bp
        jnz     .row
        popa
        ret

; -----------------------------------------------------------------------------
; draw_string - napis zakonczony zerem
;   SI = tekst, AH = kolor, BX = x, DX = y
;   Kod sterujacy 1: nastepny znak jako indeks dolny (obnizony o 3 piksele)
; -----------------------------------------------------------------------------
draw_string:
        pusha
.next:
        lodsb
        test    al, al
        jz      .done
        cmp     al, 1
        jne     .normal
        lodsb
        push    dx
        add     dx, 3
        call    draw_char
        pop     dx
        add     bx, 7
        jmp     .next
.normal:
        call    draw_char
        add     bx, 8
        jmp     .next
.done:
        popa
        ret

; -----------------------------------------------------------------------------
; draw_string_sh - napis z czarnym cieniem (przesuniecie 1,1)
; -----------------------------------------------------------------------------
draw_string_sh:
        push    ax
        push    bx
        push    dx
        push    ax
        xor     ah, ah
        inc     bx
        inc     dx
        call    draw_string
        dec     bx
        dec     dx
        pop     ax
        call    draw_string
        pop     dx
        pop     bx
        pop     ax
        ret

; -----------------------------------------------------------------------------
; draw_string_c - napis wysrodkowany w poziomie na calym ekranie (z cieniem)
;   SI = tekst, AH = kolor, DX = y
; -----------------------------------------------------------------------------
draw_string_c:
        push    bx
        call    str_len                 ; CX = dlugosc
        mov     bx, cx
        shl     bx, 3
        neg     bx
        add     bx, SCR_W
        shr     bx, 1
        call    draw_string_sh
        pop     bx
        ret

; -----------------------------------------------------------------------------
; str_len - CX = liczba znakow w napisie SI (bez kodow sterujacych)
; -----------------------------------------------------------------------------
str_len:
        push    si
        push    ax
        xor     cx, cx
.l:
        lodsb
        test    al, al
        jz      .e
        cmp     al, 1
        je      .l
        inc     cx
        jmp     .l
.e:
        pop     ax
        pop     si
        ret

; -----------------------------------------------------------------------------
; draw_char_big - znak powiekszony CL razy (kazdy piksel = kwadrat CLxCL)
;   AL = znak, AH = kolor, BX = x, DX = y, CL = skala
; -----------------------------------------------------------------------------
draw_char_big:
        pusha
        call    font_ptr
        mov     [dcb_col], ah
        mov     [dcb_scale], cl
        mov     [dcb_y], dx
        mov     [dcb_x], bx
        mov     byte [dcb_row], 8
.row:
        mov     al, [si]
        inc     si
        mov     [dcb_bits], al
        mov     bx, [dcb_x]
        mov     byte [dcb_cnt], 8
.px:
        shr     byte [dcb_bits], 1
        jnc     .skip
        push    si
        mov     dx, [dcb_y]
        movzx   cx, byte [dcb_scale]
        mov     si, cx
        mov     al, [dcb_col]
        call    fill_rect
        pop     si
.skip:
        movzx   ax, byte [dcb_scale]
        add     bx, ax
        dec     byte [dcb_cnt]
        jnz     .px
        movzx   ax, byte [dcb_scale]
        add     [dcb_y], ax
        dec     byte [dcb_row]
        jnz     .row
        popa
        ret

; -----------------------------------------------------------------------------
; draw_string_big - napis powiekszony, SI = tekst, AH = kolor, BX, DX, CL = skala
; -----------------------------------------------------------------------------
draw_string_big:
        pusha
        movzx   bp, cl
        shl     bp, 3                   ; szerokosc znaku = 8 * skala
.next:
        lodsb
        test    al, al
        jz      .done
        call    draw_char_big
        add     bx, bp
        jmp     .next
.done:
        popa
        ret

; -----------------------------------------------------------------------------
; draw_big_c - napis powiekszony, wysrodkowany, z cieniem
;   SI = tekst, AH = kolor, AL = kolor cienia, DX = y, CL = skala
; -----------------------------------------------------------------------------
draw_big_c:
        pusha
        push    cx
        call    str_len
        mov     bx, cx
        pop     cx
        shl     bx, 3
        movzx   bp, cl
        imul    bx, bp                  ; szerokosc napisu w pikselach
        neg     bx
        add     bx, SCR_W
        sar     bx, 1                   ; x = (320 - szer) / 2
        shr     bp, 1                   ; przesuniecie cienia = skala/2 (min. 1)
        jnz     .off_ok
        inc     bp
.off_ok:
        push    ax
        mov     ah, al                  ; najpierw cien
        add     bx, bp
        add     dx, bp
        call    draw_string_big
        sub     bx, bp
        sub     dx, bp
        pop     ax
        call    draw_string_big         ; potem wlasciwy napis
        popa
        ret

; -----------------------------------------------------------------------------
; num_to_str - zamienia liczbe na tekst z zerami wiodacymi
;   AX = wartosc, CX = liczba cyfr (1..5)  ->  SI = napis (w numbuf)
; -----------------------------------------------------------------------------
num_to_str:
        push    ax
        push    bx
        push    cx
        push    dx
        push    di
        mov     di, numbuf
        add     di, cx
        mov     byte [di], 0
        mov     bx, 10
.dig:
        dec     di
        xor     dx, dx
        div     bx
        add     dl, '0'
        mov     [di], dl
        loop    .dig
        mov     si, di
        pop     di
        pop     dx
        pop     cx
        pop     bx
        pop     ax
        ret

; -----------------------------------------------------------------------------
; draw_number - liczba dziesietna z zerami wiodacymi (z cieniem)
;   AX = wartosc, CX = liczba cyfr (1..5), BX = x, DX = y, SI = kolor (mlodszy bajt)
; -----------------------------------------------------------------------------
draw_number:
        pusha
        push    si
        call    num_to_str
        pop     ax
        mov     ah, al
        call    draw_string_sh
        popa
        ret

; -----------------------------------------------------------------------------
;  Paleta: start, liczba, R0,G0,B0, R1,G1,B1
; -----------------------------------------------------------------------------
palette_table:
        db  0, 1,   0,  0,  0,    0,  0,  0     ; 0  czern
        db  1, 1,   2,  3, 10,    2,  3, 10     ; 1  tlo ekranu
        db  2, 1,  11, 13, 18,   11, 13, 18     ; 2  podloga A
        db  3, 1,  13, 15, 21,   13, 15, 21     ; 3  podloga B
        db  4, 1,   7,  8, 12,    7,  8, 12     ; 4  fuga
        db  5, 1,  44, 44, 50,   44, 44, 50     ; 5  sciana jasna
        db  6, 1,  29, 29, 36,   29, 29, 36     ; 6  sciana srodek
        db  7, 1,  13, 13, 19,   13, 13, 19     ; 7  sciana ciemna
        db  8, 1,  16, 60, 50,   16, 60, 50     ; 8  membrana jasna
        db  9, 1,   6, 32, 30,    6, 32, 30     ; 9  membrana ciemna
        db 10, 1,   4,  6, 17,    4,  6, 17     ; 10 panel HUD
        db 11, 1,  18, 30, 52,   18, 30, 52     ; 11 ramka HUD
        db 12, 1,  63, 63, 63,   63, 63, 63     ; 12 bialy
        db 13, 1,  63, 56, 12,   63, 56, 12     ; 13 zolty
        db 14, 1,  20, 58, 63,   20, 58, 63     ; 14 cyjan
        db 15, 1,  36, 38, 44,   36, 38, 44     ; 15 szary
        db 16, 8,  18, 18, 22,   63, 63, 63     ; 16-23 wodor H (bialy)
        db 24, 8,   4,  4,  6,   40, 40, 44     ; 24-31 wegiel C (ciemnoszary)
        db 32, 8,  16,  0,  0,   63, 32, 28     ; 32-39 tlen O (czerwony)
        db 40, 8,   0,  2, 18,   30, 44, 63     ; 40-47 azot N (niebieski)
        db 48, 1,  54, 54, 50,   54, 54, 50     ; 48 wiazanie jasne
        db 49, 1,  26, 26, 26,   26, 26, 26     ; 49 wiazanie ciemne
        db 50, 1,  63, 60,  0,   63, 60,  0     ; 50 kursor zolty
        db 51, 1,   8, 63, 16,    8, 63, 16     ; 51 kursor zielony
        db 52, 1,  63, 12, 12,   63, 12, 12     ; 52 czerwony
        db 53, 1,  20, 63, 20,   20, 63, 20     ; 53 zielony
        db 54, 1,   6,  6,  8,    6,  6,  8     ; 54 ciemna litera
        db 55, 1,  48, 24, 63,   48, 24, 63     ; 55 fiolet
        db 56, 8,  30,  6,  0,   63, 58, 20     ; 56-63 portal A (pomaranczowy)
        db 64, 8,  14,  0, 26,   58, 36, 63     ; 64-71 portal B (fioletowy)
        db 80, 1,  63, 63, 63,   63, 63, 63     ; 80 blysk (zmieniany dynamicznie)
        db 81, 1,   8, 10, 26,    8, 10, 26     ; 81 pasek tytulowy
        db  0, 0,   0,  0,  0,    0,  0,  0     ; koniec

; -----------------------------------------------------------------------------
;  Czcionka 8x8, znaki ASCII 32..90. Bit 0 = lewy piksel wiersza.
; -----------------------------------------------------------------------------
font8x8:
        db 0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00   ; ' '
        db 0x18,0x3C,0x3C,0x18,0x18,0x00,0x18,0x00   ; '!'
        db 0x36,0x36,0x00,0x00,0x00,0x00,0x00,0x00   ; '"'
        db 0x36,0x36,0x7F,0x36,0x7F,0x36,0x36,0x00   ; '#'
        db 0x0C,0x3E,0x03,0x1E,0x30,0x1F,0x0C,0x00   ; '$'
        db 0x00,0x63,0x33,0x18,0x0C,0x66,0x63,0x00   ; '%'
        db 0x1C,0x36,0x1C,0x6E,0x3B,0x33,0x6E,0x00   ; '&'
        db 0x06,0x06,0x03,0x00,0x00,0x00,0x00,0x00   ; '''
        db 0x18,0x0C,0x06,0x06,0x06,0x0C,0x18,0x00   ; '('
        db 0x06,0x0C,0x18,0x18,0x18,0x0C,0x06,0x00   ; ')'
        db 0x00,0x66,0x3C,0xFF,0x3C,0x66,0x00,0x00   ; '*'
        db 0x00,0x0C,0x0C,0x3F,0x0C,0x0C,0x00,0x00   ; '+'
        db 0x00,0x00,0x00,0x00,0x00,0x0C,0x0C,0x06   ; ','
        db 0x00,0x00,0x00,0x3F,0x00,0x00,0x00,0x00   ; '-'
        db 0x00,0x00,0x00,0x00,0x00,0x0C,0x0C,0x00   ; '.'
        db 0x60,0x30,0x18,0x0C,0x06,0x03,0x01,0x00   ; '/'
        db 0x3E,0x63,0x73,0x7B,0x6F,0x67,0x3E,0x00   ; '0'
        db 0x0C,0x0E,0x0C,0x0C,0x0C,0x0C,0x3F,0x00   ; '1'
        db 0x1E,0x33,0x30,0x1C,0x06,0x33,0x3F,0x00   ; '2'
        db 0x1E,0x33,0x30,0x1C,0x30,0x33,0x1E,0x00   ; '3'
        db 0x38,0x3C,0x36,0x33,0x7F,0x30,0x78,0x00   ; '4'
        db 0x3F,0x03,0x1F,0x30,0x30,0x33,0x1E,0x00   ; '5'
        db 0x1C,0x06,0x03,0x1F,0x33,0x33,0x1E,0x00   ; '6'
        db 0x3F,0x33,0x30,0x18,0x0C,0x0C,0x0C,0x00   ; '7'
        db 0x1E,0x33,0x33,0x1E,0x33,0x33,0x1E,0x00   ; '8'
        db 0x1E,0x33,0x33,0x3E,0x30,0x18,0x0E,0x00   ; '9'
        db 0x00,0x0C,0x0C,0x00,0x00,0x0C,0x0C,0x00   ; ':'
        db 0x00,0x0C,0x0C,0x00,0x00,0x0C,0x0C,0x06   ; ';'
        db 0x18,0x0C,0x06,0x03,0x06,0x0C,0x18,0x00   ; '<'
        db 0x00,0x00,0x3F,0x00,0x00,0x3F,0x00,0x00   ; '='
        db 0x06,0x0C,0x18,0x30,0x18,0x0C,0x06,0x00   ; '>'
        db 0x1E,0x33,0x30,0x18,0x0C,0x00,0x0C,0x00   ; '?'
        db 0x3E,0x63,0x7B,0x7B,0x7B,0x03,0x1E,0x00   ; '@'
        db 0x0C,0x1E,0x33,0x33,0x3F,0x33,0x33,0x00   ; 'A'
        db 0x3F,0x66,0x66,0x3E,0x66,0x66,0x3F,0x00   ; 'B'
        db 0x3C,0x66,0x03,0x03,0x03,0x66,0x3C,0x00   ; 'C'
        db 0x1F,0x36,0x66,0x66,0x66,0x36,0x1F,0x00   ; 'D'
        db 0x7F,0x46,0x16,0x1E,0x16,0x46,0x7F,0x00   ; 'E'
        db 0x7F,0x46,0x16,0x1E,0x16,0x06,0x0F,0x00   ; 'F'
        db 0x3C,0x66,0x03,0x03,0x73,0x66,0x7C,0x00   ; 'G'
        db 0x33,0x33,0x33,0x3F,0x33,0x33,0x33,0x00   ; 'H'
        db 0x1E,0x0C,0x0C,0x0C,0x0C,0x0C,0x1E,0x00   ; 'I'
        db 0x78,0x30,0x30,0x30,0x33,0x33,0x1E,0x00   ; 'J'
        db 0x67,0x66,0x36,0x1E,0x36,0x66,0x67,0x00   ; 'K'
        db 0x0F,0x06,0x06,0x06,0x46,0x66,0x7F,0x00   ; 'L'
        db 0x63,0x77,0x7F,0x7F,0x6B,0x63,0x63,0x00   ; 'M'
        db 0x63,0x67,0x6F,0x7B,0x73,0x63,0x63,0x00   ; 'N'
        db 0x1C,0x36,0x63,0x63,0x63,0x36,0x1C,0x00   ; 'O'
        db 0x3F,0x66,0x66,0x3E,0x06,0x06,0x0F,0x00   ; 'P'
        db 0x1E,0x33,0x33,0x33,0x3B,0x1E,0x38,0x00   ; 'Q'
        db 0x3F,0x66,0x66,0x3E,0x36,0x66,0x67,0x00   ; 'R'
        db 0x1E,0x33,0x07,0x0E,0x38,0x33,0x1E,0x00   ; 'S'
        db 0x3F,0x2D,0x0C,0x0C,0x0C,0x0C,0x1E,0x00   ; 'T'
        db 0x33,0x33,0x33,0x33,0x33,0x33,0x3F,0x00   ; 'U'
        db 0x33,0x33,0x33,0x33,0x33,0x1E,0x0C,0x00   ; 'V'
        db 0x63,0x63,0x63,0x6B,0x7F,0x77,0x63,0x00   ; 'W'
        db 0x63,0x63,0x36,0x1C,0x1C,0x36,0x63,0x00   ; 'X'
        db 0x33,0x33,0x33,0x1E,0x0C,0x0C,0x1E,0x00   ; 'Y'
        db 0x7F,0x63,0x31,0x18,0x4C,0x66,0x7F,0x00   ; 'Z'

; -----------------------------------------------------------------------------
;  Zmienne modulu VGA (BSS)
; -----------------------------------------------------------------------------
section .bss
seg_back        resw 1                  ; segment bufora tylnego (64000 B)
seg_bg          resw 1                  ; segment bufora tla (64000 B)
dcb_x           resw 1
dcb_y           resw 1
dcb_col         resb 1
dcb_scale       resb 1
dcb_row         resb 1
dcb_cnt         resb 1
dcb_bits        resb 1
numbuf          resb 8
section .text
