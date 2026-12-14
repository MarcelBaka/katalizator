# CHEMIA BEZ GRANIC - budowanie i uruchamianie
NASM    ?= nasm
DOSBOX  ?= dosbox
QEMU    ?= qemu-system-i386
# np. QEMU_AUDIO="-audiodev coreaudio,id=a0 -machine pcspk-audiodev=a0"
QEMU_AUDIO ?=
TARGET  := chemia.com
SOURCES := main.asm vga.asm sprites.asm levels.asm sound.asm

.PHONY: all run run-dosbox run-qemu test-level clean

all: $(TARGET)

$(TARGET): $(SOURCES)
	$(NASM) -f bin main.asm -o $(TARGET)

# Uruchomienie w DOSBox. Logika gry jest taktowana zegarem BIOS, wiec tempo
# rozgrywki nie zalezy od ustawienia cycles (wiecej cykli = plynniejszy obraz).
run: run-dosbox

run-dosbox: $(TARGET)
	$(DOSBOX) $(TARGET) -exit

# Alternatywa: QEMU wymaga obrazu dyskietki/dysku z DOS-em (np. FreeDOS),
# na ktory nalezy skopiowac chemia.com. Ustaw DOSIMG=sciezka/do/obrazu.img
run-qemu: $(TARGET)
	@test -n "$(DOSIMG)" || (echo "Ustaw DOSIMG=obraz_dysku_z_DOS.img"; exit 1)
	$(QEMU) -drive file=$(DOSIMG),format=raw $(QEMU_AUDIO)

# Wersja testowa startujaca od poziomu LEVEL (1..5), np.: make test-level LEVEL=5
test-level: $(SOURCES)
	$(NASM) -f bin -dSTART_LEVEL=$$(( $(LEVEL) - 1 )) main.asm -o chemia_l$(LEVEL).com

clean:
	rm -f $(TARGET) chemia_l*.com
