; =============================================================================
;  sound.asm  -  nieblokujace efekty dzwiekowe na PC Speakerze.
;
;  PIT kanal 2 (porty 42h/43h) generuje fale prostokatna, bramka i glosnik
;  wlaczane bitami 0-1 portu 61h. Efekt to lista par slow:
;      dzielnik (1193182 / czestotliwosc), czas trwania w tyknieciach BIOS
;  Dzielnik 1 = pauza, dzielnik 0 = koniec efektu.
;  sound_update wywolywane w kazdej klatce przelacza nuty wg zegara BIOS,
;  wiec gra nigdy nie czeka na dzwiek.
; =============================================================================

PIT_FREQ        equ 1193182
%define NOTE(f) (PIT_FREQ / (f))
SFX_REST            equ 1

; -----------------------------------------------------------------------------
; speaker_on - AX = dzielnik PIT
; -----------------------------------------------------------------------------
speaker_on:
        push    ax
        push    ax
        mov     al, 0B6h                ; kanal 2, lo/hi, tryb 3, binarnie
        out     43h, al
        pop     ax
        out     42h, al
        mov     al, ah
        out     42h, al
        in      al, 61h
        or      al, 3
        out     61h, al
        pop     ax
        ret

; -----------------------------------------------------------------------------
; speaker_off - wylacza glosnik
; -----------------------------------------------------------------------------
speaker_off:
        push    ax
        in      al, 61h
        and     al, 0FCh
        out     61h, al
        pop     ax
        ret

; -----------------------------------------------------------------------------
; sound_play - SI = adres efektu; przerywa biezacy efekt
; -----------------------------------------------------------------------------
sound_play:
        push    si
        mov     [sfx_ptr], si
        mov     byte [sfx_active], 1
        call    sound_next_note
        pop     si
        ret

; -----------------------------------------------------------------------------
; sound_next_note - pobiera kolejna nute efektu
; -----------------------------------------------------------------------------
sound_next_note:
        push    ax
        push    cx
        push    si
        mov     si, [sfx_ptr]
        lodsw
        test    ax, ax
        jz      .end
        mov     cx, ax
        lodsw
        mov     [sfx_len], ax
        mov     [sfx_ptr], si
        mov     ax, [cur_tick]
        mov     [sfx_start], ax
        cmp     cx, SFX_REST
        je      .rest
        mov     ax, cx
        call    speaker_on
        jmp     .ret
.rest:
        call    speaker_off
        jmp     .ret
.end:
        mov     byte [sfx_active], 0
        call    speaker_off
.ret:
        pop     si
        pop     cx
        pop     ax
        ret

; -----------------------------------------------------------------------------
; sound_update - wywolywane w kazdej klatce petli glownej
; -----------------------------------------------------------------------------
sound_update:
        cmp     byte [sfx_active], 0
        je      .ret
        mov     ax, [cur_tick]
        sub     ax, [sfx_start]
        cmp     ax, [sfx_len]
        jb      .ret
        call    sound_next_note
.ret:
        ret

; -----------------------------------------------------------------------------
; sound_stop - natychmiastowe wyciszenie
; -----------------------------------------------------------------------------
sound_stop:
        mov     byte [sfx_active], 0
        call    speaker_off
        ret

; -----------------------------------------------------------------------------
;  Efekty dzwiekowe
; -----------------------------------------------------------------------------
sfx_select:     dw NOTE(1200), 1, NOTE(1600), 1, 0, 0
sfx_release:    dw NOTE(900), 1, NOTE(600), 1, 0, 0
sfx_hit:        dw NOTE(160), 1, NOTE(110), 2, 0, 0
sfx_blocked:    dw NOTE(90), 3, 0, 0
sfx_portal:     dw NOTE(500), 1, NOTE(800), 1, NOTE(1200), 1
                dw NOTE(1800), 1, NOTE(2600), 2, 0, 0
sfx_go:         dw NOTE(523), 2, NOTE(784), 2, NOTE(1047), 3, 0, 0
sfx_synth:      dw NOTE(523), 2, NOTE(659), 2, NOTE(784), 2, NOTE(1047), 3
                dw SFX_REST, 1, NOTE(1047), 2, NOTE(1568), 5, 0, 0
sfx_victory:    dw NOTE(392), 3, NOTE(523), 3, NOTE(659), 3, NOTE(784), 5
                dw SFX_REST, 1, NOTE(659), 2, NOTE(784), 8, SFX_REST, 2
                dw NOTE(880), 3, NOTE(784), 3, NOTE(659), 3, NOTE(698), 3
                dw NOTE(784), 3, NOTE(1047), 12, 0, 0
sfx_gameover:   dw NOTE(440), 4, NOTE(370), 4, NOTE(311), 4, NOTE(262), 4
                dw NOTE(196), 10, 0, 0
sfx_tick:       dw NOTE(2000), 1, 0, 0

section .bss
sfx_ptr         resw 1
sfx_start       resw 1
sfx_len         resw 1
sfx_active      resb 1
section .text
