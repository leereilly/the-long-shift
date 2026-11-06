CC65 ?= cl65
PYTHON ?= python3
HOST_CC ?= cc
BUILD := build
CFLAGS := -t nes -Oirs --static-locals -I src

.PHONY: all test clean debug verify fceux-test
all: shift-happens.nes

shift-happens.nes: $(BUILD)/shift-happens.nes
	cp $< $@

$(BUILD):
	mkdir -p $(BUILD)

$(BUILD)/tiles.chr: tools/assets.py | $(BUILD)
	$(PYTHON) tools/assets.py $(BUILD)/tiles.chr

$(BUILD)/shift-happens.nes: src/start.s src/hardware.s src/main.c src/game.c src/game.h src/levels.c src/nes.h nes.cfg $(BUILD)/tiles.chr
	$(CC65) $(CFLAGS) -C nes.cfg -m $(BUILD)/shift-happens.map -Ln $(BUILD)/shift-happens.lbl -o $@ src/start.s src/hardware.s src/main.c src/game.c src/levels.c

$(BUILD)/test-game: tests/test_game.c src/game.c src/game.h src/levels.c | $(BUILD)
	$(HOST_CC) -std=c99 -Wall -Wextra -Werror -pedantic -fsanitize=undefined,address -g -I src tests/test_game.c src/game.c src/levels.c -o $@

test: $(BUILD)/test-game
	./$(BUILD)/test-game

debug: $(BUILD)/tiles.chr
	$(CC65) $(CFLAGS) -D DEBUG_FLIGHTS -C nes.cfg -m $(BUILD)/debug.map -Ln $(BUILD)/debug.lbl -o $(BUILD)/shift-happens-debug.nes src/start.s src/hardware.s src/main.c src/game.c src/levels.c

verify: all debug test
	node tests/emulator.mjs

fceux-test: all
	$(PYTHON) tools/test_fceux.py

clean:
	rm -f shift-happens.nes $(BUILD)/shift-happens.nes $(BUILD)/shift-happens-debug.nes $(BUILD)/tiles.chr $(BUILD)/test-game $(BUILD)/*.map $(BUILD)/*.lbl src/*.o
