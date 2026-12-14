# KATALIZATOR: chemia bez granic

Logiczno-zręcznościowa gra retro dla DOS, napisana w czystym asemblerze x86 (NASM),
16-bitowy tryb rzeczywisty, plik wykonywalny `.COM` (~8 KB). Bez bibliotek C
i zewnętrznych silników: grafika VGA, czcionka, sprite'y, dźwięk i fizyka są
zaimplementowane od zera.

Jesteś badaczem w międzynarodowym laboratorium. Z pojedynczych atomów
ślizgających się po planszy syntetyzujesz cząsteczki, przerzucając atomy przez
portale katalizatorów i półprzepuszczalne membrany, zanim skończy się czas.

![Ekran tytułowy](screenshots/01_menu.png)

| Portal katalizatora przenosi atom za barierę | Membrana przepuszcza tylko wodór |
|---|---|
| ![Poziom 2: portal](screenshots/02_portal.png) | ![Poziom 4: membrana](screenshots/03_membrana.png) |
| **Synteza etanolu, poziom 5** | **Ekran zwycięstwa** |
| ![Poziom 5: synteza](screenshots/04_synteza.png) | ![Zwycięstwo](screenshots/05_zwyciestwo.png) |

## Jak uruchomić

Gra to jeden plik `kataliza.com`, gotowy w repozytorium; nie trzeba niczego
kompilować. Potrzebny jest tylko emulator DOS-a.

### 1. Pobierz grę

```bash
git clone https://github.com/MarcelBaka/katalizator.git
cd katalizator
```

Albo bez gita: na stronie repozytorium kliknij **Code → Download ZIP**
i rozpakuj archiwum.

### 2. Zainstaluj emulator DOSBox

Wystarczy dowolny z nich:

- **DOSBox Staging**: https://www.dosbox-staging.org (Windows, macOS, Linux),
- **DOSBox-X**: https://dosbox-x.com,
- klasyczny **DOSBox**: https://www.dosbox.com.

Na Linuksie (Debian/Ubuntu) najprościej:

```bash
sudo apt install dosbox
```

### 3. Uruchom

**Najprościej (każdy system):** przeciągnij plik `kataliza.com` na ikonę
DOSBoxa. Gra wystartuje od razu.

**Z terminala** (macOS / Linux / Windows), w folderze z grą:

```bash
dosbox kataliza.com
```

(Na macOS i Windows polecenie `dosbox` działa tylko wtedy, gdy instalator
dodał je do ścieżki; w przeciwnym razie użyj przeciągania pliku na ikonę.)

**Ręcznie, w samym DOSBoxie** (np. gdy gra leży w `C:\gry\katalizator`
albo `~/gry/katalizator`), wpisz w oknie DOSBoxa:

```
mount c C:\gry\katalizator
c:
kataliza
```

Przydatne klawisze DOSBoxa: **Alt+Enter** przełącza pełny ekran,
**Ctrl+F10** zwalnia mysz. Tempo gry jest liczone z zegara BIOS, więc działa
jednakowo przy każdym ustawieniu szybkości emulatora.

### Kompilacja ze źródeł (opcjonalnie)

Wymaga NASM 2.x lub nowszego (`brew install nasm`, `sudo apt install nasm`,
albo https://nasm.us na Windows):

```bash
make            # nasm -f bin main.asm -o kataliza.com
make run        # kompiluje i uruchamia w DOSBoxie
```

Bez `make`:

```bash
nasm -f bin main.asm -o kataliza.com
```

Inne cele: `make test-level LEVEL=5` buduje wersję zaczynającą od wybranego
poziomu (`kataliza5.com`), a `make run-qemu DOSIMG=freedos.img` uruchamia grę
w QEMU z obrazu dysku z DOS-em, na który skopiowano `kataliza.com`.

Prawdziwy sprzęt lub inny DOS: procesor 386+, karta VGA, ok. 200 KB wolnej
pamięci konwencjonalnej.

## Zasady

Na planszy 12×10 pól leżą pojedyncze atomy. Wybierz atom kursorem, chwyć go
i nadaj mu kierunek: atom **ślizga się, dopóki nie uderzy** w ścianę, inny atom
lub krawędź planszy (nie da się go zatrzymać w połowie drogi). Ułóż na planszy,
w dowolnym miejscu, dokładnie taki układ, jak cząsteczka w okienku podglądu po
prawej. Liczy się też kierunek wypustek wiązań (`-` pojedyncze, `=` podwójne),
więc każdy atom ma w cząsteczce swoje miejsce. Ułożenie struktury wywołuje
reakcję syntezy (błysk i dźwięk) i przejście do kolejnego etapu.

Motyw „bez granic”:

- **Portale katalizatorów A ⇄ B**: atom, który wjedzie w portal, wychodzi
  z drugiego portalu i jedzie dalej w tym samym kierunku. Jeśli wyjście jest
  zajęte, portal działa jak ściana.
- **Membrany półprzepuszczalne** (zielona siateczka): przepuszczają tylko
  lekki wodór **H**, a zatrzymują C, O i N.

Atomy (kolory CPK): **H** biały (1 wiązanie), **C** ciemnoszary (4),
**O** czerwony (2), **N** niebieski (3).

| Poziom | Motyw | Cząsteczka | Nowość | Czas |
|---|---|---|---|---|
| 1 | Atmosfera | woda H₂O (H–O–H) | ślizganie atomów | 2:00 |
| 2 | Węgiel i tlen | CO₂ (O=C=O) | bariera i portal | 2:30 |
| 3 | Chemia organiczna | metan CH₄ | portale wbudowane w ścianę | 3:30 |
| 4 | Membrany | amoniak NH₃ | membrana tylko dla H | 3:30 |
| 5 | Wielka synteza | etanol C₂H₅OH (9 atomów) | dwie komory, portal i membrany | 5:30 |

Każdy poziom ma rozwiązanie sprawdzone automatycznie, z tą samą fizyką
poślizgu co w grze. Znane rozwiązania mają kolejno 4, 7, 20, 11 i 21 ruchów
(dla poziomów 3–5 nie muszą to być rozwiązania najkrótsze).

**Punkty** za ukończony poziom: `250 × nr poziomu + 5 × pozostałe sekundy
+ 10 × (60 − ruchy)` (ostatni składnik tylko przy mniej niż 60 ruchach).
Gdy czas się skończy, gra kończy się ekranem **KONIEC GRY**.

## Sterowanie

| Klawisz | Działanie |
|---|---|
| Strzałki / `W` `A` `S` `D` | ruch kursora; z chwyconym atomem: wystrzelenie go w tym kierunku |
| `SPACJA` / `ENTER` | chwyć atom pod kursorem / puść atom; START w menu |
| `R` | natychmiastowy restart poziomu (układ wraca, **czas biegnie dalej**) |
| `ESC` | z gry: powrót do menu; z menu: wyjście do DOS |

## Struktura projektu

| Plik | Zawartość |
|---|---|
| `main.asm` | punkt wejścia (`org 100h`), układ pamięci, pętla główna, maszyna stanów MENU / GRA / LEVEL_CLEAR / GAME_OVER / VICTORY, logika ruchu, HUD, ekrany |
| `vga.asm` | tryb 13h, paleta (rampy kolorów), podwójne buforowanie, synchronizacja z powrotem pionowym `3DAh`, prostokąty, czcionka 8×8 (A–Z, 0–9, znaki), napisy zwykłe / powiększone / z indeksem dolnym, liczby |
| `sprites.asm` | proceduralne generowanie sprite'ów 16×16: cieniowane kule atomów z wypustkami wiązań i symbolem, podłoga, ceglana ściana, membrana, wirujące portale, kursor; procedury blitowania |
| `levels.asm` | mapy 5 poziomów, wzorce cząsteczek, ładowanie poziomu, kolizje (ściany / membrany / portale), dopasowanie wzorca na planszy |
| `sound.asm` | nieblokujący sekwencer efektów na PC Speakerze (PIT kanał 2, porty `42h` / `43h` / `61h`) |

### Układ pamięci

Program `.COM` zajmuje jeden 64-kilobajtowy segment (kod, dane, BSS
z generowanymi sprite'ami ok. 4 KB, stos na końcu segmentu). Na starcie blok
programu jest zmniejszany do 64 KB (`INT 21h/4Ah`), po czym z DOS-u przydzielane
są dwa osobne segmenty po 64 000 B (`INT 21h/48h`):

- `seg_bg`: statyczne tło sceny (plansza, panel HUD, napisy), rysowane raz na
  poziom,
- `seg_back`: bufor tylny. W każdej klatce: tło → bufor (`rep movsd`), elementy
  ruchome, a potem kopia do `A000:0000` w czasie powrotu pionowego (bez migotania).

### Czas i animacja

Czas gry, prędkość poślizgu (8 px na tyknięcie, czyli ok. 9 pól/s), miganie,
długość nut i animacje ekranów są liczone z licznika BIOS `0040:006Ch`
(18,2 Hz), więc gra działa tak samo niezależnie od szybkości emulowanego CPU.
Klawiatura jest odczytywana nieblokująco przez `INT 16h`, a tekst rysowany
własną czcionką prosto do bufora (bez BIOS-u).
