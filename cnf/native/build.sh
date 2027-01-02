#!/bin/sh
# Builds ../squeegta-cnf.dll (mingw-w64). The name it gets in CNF's mods folder, 00-squeegta.dll, makes it the first one loaded.
set -e
cd "$(dirname "$0")"
x86_64-w64-mingw32-gcc -std=c11 -O2 -Wall -Wextra -Wno-cast-function-type -municode -D__USE_MINGW_ANSI_STDIO=0 -shared -static -s -Wl,--no-insert-timestamp \
    -o ../squeegta-cnf.dll squeegta-cnf.c
# Its test (test.c says how to use it).
printf 'LIBRARY DSTORAGE.dll\nEXPORTS\nDStorageGetFactory\n' > dstorage.def
x86_64-w64-mingw32-dlltool -d dstorage.def -l dstorage.a
x86_64-w64-mingw32-gcc -std=gnu11 -D__USE_MINGW_ANSI_STDIO=0 -municode -Os -s -Wl,--no-insert-timestamp -o test.exe test.c dstorage.a
rm dstorage.def dstorage.a
