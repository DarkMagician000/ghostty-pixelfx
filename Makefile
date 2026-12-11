CC      := cc
CFLAGS  := -O3 -std=c11 -Wall -Wextra
BIN     := bin/pixelfx-term
SRC     := src/pixelfx_term.c

.PHONY: all bin pack zenitsu zenitsu-all setup clean

all: bin

bin: $(BIN)

$(BIN): $(SRC)
	@mkdir -p bin
	$(CC) $(CFLAGS) -o $(BIN) $(SRC)

setup:
	@if [ ! -d vendor/pixelfx ]; then \
		git clone --depth 1 https://github.com/patch-gg/pixelfx vendor/pixelfx; \
	fi

pack: setup
	node tools/bake-pack.mjs

zenitsu:
	node tools/bake-character.mjs

zenitsu-all:
	node tools/bake-character.mjs --all-forms

clean:
	rm -f $(BIN)
