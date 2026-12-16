CC ?= cc
CFLAGS ?= -std=c11 -O2 -Wall -Wextra
CPPFLAGS += -Icore/include -Iui/include
SRC = core/src/baccus_core.c core/src/features_table.c core/src/baccus_ext.c core/src/baccus_light.c core/src/baccus_log.c ui/src/baccus_ui.c platform/desktop/main.c

all: build/baccus

build/baccus: $(SRC) core/include/baccus_core.h ui/include/baccus_ui.h
	mkdir -p build
	$(CC) $(CPPFLAGS) $(CFLAGS) $(SRC) -o $@ -lm

features:
	python3 scripts/generate_features.py

test: build/baccus
	./build/baccus --selftest

clean:
	rm -rf build

.PHONY: all features test clean
