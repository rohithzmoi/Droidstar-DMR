# ---------------------------------------------------------------------------
# libgsm 1.0.22 (GSM 06.10 Full-Rate), Jutta Degener / Carsten Bormann,
# TU Berlin - freie Lizenz, siehe COPYRIGHT (Hinweis muss erhalten bleiben).
# Quelle: https://www.quut.com/gsm/  (gsm-1.0.22.tar.gz)
# Benoetigt vom EchoLink-Modus (echolink.cpp): 4 GSM-Frames je RTP-Paket.
# Wird als Quellcode mitkompiliert (keine Binaerbibliothek), analog opus.pri.
# Anpassungen fuer DroitStar:
#  - interne Header umbenannt (config.h -> gsm_config.h, private.h ->
#    gsm_private.h, proto.h -> gsm_proto.h, unproto.h -> gsm_unproto.h),
#    damit sie keine gleichnamigen Header anderer Bibliotheken verdecken
#  - Kern-Quellen mit Praefix "gsm610_" (add.c, code.c, decode.c, lpc.c ...),
#    weil qmake alle Objektdateien in ein Verzeichnis legt und z. B.
#    lpc.o (codec2) bzw. decode.o (imbe_vocoder) sonst kollidieren
#  - SASR/NeedFunctionPrototypes in gsm_config.h statt Makefile-Defines
# Kein INCLUDEPATH-Eintrag noetig: echolink.cpp bindet
# "third_party/gsm/gsm.h" direkt ein, die Quellen finden ihre Header im
# eigenen Verzeichnis.
# ---------------------------------------------------------------------------

HEADERS += \
    $$PWD/gsm.h \
    $$PWD/gsm_config.h \
    $$PWD/gsm_private.h \
    $$PWD/gsm_proto.h \
    $$PWD/gsm_unproto.h

SOURCES += \
    $$PWD/gsm610_add.c \
    $$PWD/gsm610_code.c \
    $$PWD/gsm610_decode.c \
    $$PWD/gsm610_long_term.c \
    $$PWD/gsm610_lpc.c \
    $$PWD/gsm610_preprocess.c \
    $$PWD/gsm610_rpe.c \
    $$PWD/gsm610_short_term.c \
    $$PWD/gsm610_table.c \
    $$PWD/gsm_create.c \
    $$PWD/gsm_decode.c \
    $$PWD/gsm_destroy.c \
    $$PWD/gsm_encode.c \
    $$PWD/gsm_option.c
