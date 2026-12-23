# ---------------------------------------------------------------------------
# zlib 1.3.1 (https://zlib.net, zlib-Lizenz, siehe LICENSE)
# Wird mitkompiliert, wenn kein System-zlib verfuegbar ist (Windows ohne
# MSYS2-Paket mingw-w64-x86_64-zlib). Benoetigt von httpmanager.cpp
# (#include <zlib.h>, inflate fuer gzip-Antworten).
# Nur zlib.h/zconf.h liegen im oeffentlichen Includepfad (include/), damit
# interne Header wie deflate.h/trees.h keine Projekt-Header verdecken.
# ---------------------------------------------------------------------------

INCLUDEPATH += $$PWD/include

SOURCES += \
    $$PWD/adler32.c \
    $$PWD/compress.c \
    $$PWD/crc32.c \
    $$PWD/deflate.c \
    $$PWD/infback.c \
    $$PWD/inffast.c \
    $$PWD/inflate.c \
    $$PWD/inftrees.c \
    $$PWD/trees.c \
    $$PWD/uncompr.c \
    $$PWD/zutil.c
