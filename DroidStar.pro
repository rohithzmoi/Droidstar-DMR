QT += quick quickcontrols2 network multimedia core gui concurrent

unix:!ios:QT += serialport
win32:QT += serialport
QT += widgets
QT += positioning
!win32:LIBS += -ldl
win32:LIBS += -lws2_32
win32:QMAKE_LFLAGS += -static
# --enable-stdcall-fixup is a GNU-ld option: only for MinGW-GCC, via -Wl,
# (llvm-mingw/clang do not know it; on 64-bit Windows it has no effect anyway)
win32-g++: QMAKE_LFLAGS_WINDOWS += -Wl,--enable-stdcall-fixup
RC_ICONS = images/droidstar.ico
ICON = images/droidstar.icns
macx:LIBS += -framework AVFoundation -framework Accelerate -framework Metal -framework MetalKit
macx:DEFINES += GGML_USE_ACCELERATE GGML_USE_METAL
macx:QMAKE_MACOSX_DEPLOYMENT_TARGET = 12.0
macx:QMAKE_INFO_PLIST = Info.plist.mac
ios:LIBS += -framework AVFoundation -framework AudioToolbox -framework UIKit -framework MobileCoreServices -framework MediaPlayer -framework Accelerate -framework Metal -framework MetalKit -framework UserNotifications -framework Speech -framework CoreML -framework CoreBluetooth -lz
ios:IPHONESIMULATOR_ARCHS = x86_64 arm64
ios:CONFIG(iphonesimulator, iphoneos|iphonesimulator):LIBS += -L$$PWD/third_party/sherpa-onnx/lib/ios-simulator -lsherpa-onnx -lonnxruntime
ios:CONFIG(iphoneos, iphoneos|iphonesimulator):LIBS += -L$$PWD/third_party/sherpa-onnx/lib/ios-arm64 -lsherpa-onnx -lonnxruntime
ios:DEFINES += GGML_USE_ACCELERATE GGML_USE_METAL
ios:QMAKE_IOS_DEPLOYMENT_TARGET=15.1
ios:QMAKE_TARGET_BUNDLE_PREFIX = org.dudetronics
ios:QMAKE_BUNDLE = droidstar
ios:VERSION = 0.45.07
ios:Q_ENABLE_BITCODE.name = ENABLE_BITCODE
ios:Q_ENABLE_BITCODE.value = NO
ios:QMAKE_MAC_XCODE_SETTINGS += Q_ENABLE_BITCODE
ios:QMAKE_ASSET_CATALOGS += Images.xcassets
ios:QMAKE_INFO_PLIST = Info.plist
# Determine the Git short hash once during the qmake run (instead of via
# $(shell ...) on every compiler invocation). The old call broke on project
# paths with spaces and under Windows cmd, generating foreign compiler
# arguments. Only hex characters are accepted; without Git/repo -> "unknown".
VERSION_BUILD = $$system(git -C $$shell_quote($$PWD) rev-parse --short HEAD 2>&1)
VERSION_BUILD = $$join(VERSION_BUILD, _)
!contains(VERSION_BUILD, ^[0-9a-f]+$): VERSION_BUILD = unknown
DEFINES += VERSION_NUMBER=\\\"$${VERSION_BUILD}\\\"
DEFINES += QT_DEPRECATED_WARNINGS
#DEFINES += QT_DEBUG_PLUGINS=1
#DEFINES += VOCODER_PLUGIN
#DEFINES += USE_FLITE
#DEFINES += USE_EXTERNAL_CODEC2
#DEFINES += USE_MD380_VOCODER

SOURCES += \
    CRCenc.cpp \
    fmf.cpp \
    echolink.cpp \
    echolinkdirectory.cpp \
    modeconfig.cpp \
    third_party/sstvaf/sstv_lib/sstv_color.c \
    third_party/sstvaf/sstv_lib/sstv_decode.c \
    third_party/sstvaf/sstv_lib/sstv_demod.c \
    third_party/sstvaf/sstv_lib/sstv_encode.c \
    third_party/sstvaf/sstv_lib/sstv_modes.c \
    third_party/sstvaf/sstv_lib/sstv_osc.c \
    third_party/sstvaf/sstv_lib/sstv_vis.c \
    third_party/sstvaf/sstv_lib/wefax.c \
    wavelog.cpp \
    callsignlinks.cpp \
    ios_notifications_stub.cpp \
        vuidupdater.cpp \
        LogHandler.cpp \
       Golay24128.cpp \
        M17Convolution.cpp \
        SHA256.cpp \
        YSFConvolution.cpp \
        YSFFICH.cpp \
        AudioEnhancer.cpp \
        audioengine.cpp \
        cbptc19696.cpp \
        cgolay2087.cpp \
        chamming.cpp \
        crs129.cpp \
        dcs.cpp \
        DmrDataCodec.cpp \
        DmrSmsManager.cpp \
        dmr.cpp \
        droidstar.cpp \
        pttbuttonmanager.cpp \
        pttclassifier.cpp \
        httpmanager.cpp \
        iax.cpp \
        imbe_vocoder/aux_sub.cc \
        imbe_vocoder/basicop2.cc \
        imbe_vocoder/ch_decode.cc \
        imbe_vocoder/ch_encode.cc \
        imbe_vocoder/dc_rmv.cc \
        imbe_vocoder/decode.cc \
        imbe_vocoder/dsp_sub.cc \
        imbe_vocoder/encode.cc \
        imbe_vocoder/imbe_vocoder.cc \
        imbe_vocoder/imbe_vocoder_impl.cc \
        imbe_vocoder/math_sub.cc \
        imbe_vocoder/pe_lpf.cc \
        imbe_vocoder/pitch_est.cc \
        imbe_vocoder/pitch_ref.cc \
        imbe_vocoder/qnt_sub.cc \
        imbe_vocoder/rand_gen.cc \
        imbe_vocoder/sa_decode.cc \
        imbe_vocoder/sa_encode.cc \
        imbe_vocoder/sa_enh.cc \
        imbe_vocoder/tbls.cc \
        imbe_vocoder/uv_synt.cc \
        imbe_vocoder/v_synt.cc \
        imbe_vocoder/v_uv_det.cc \
        m17.cpp \
        main.cpp \
        mode.cpp \
        nxdn.cpp \
        p25.cpp \
        ref.cpp \
        xrf.cpp \
        ysf.cpp \
        LiveActivityQtBridge.cpp \
        QsoReplayEngine.cpp \
        QsoReplayPlayer.cpp \
        ReplayWavWriter.cpp \
        TranscriptionEngine.cpp \
        NetReminderManager.cpp \
        third_party/whisper/whisper.cpp \
        third_party/whisper/ggml.c \
        third_party/whisper/ggml-alloc.c \
        third_party/whisper/ggml-backend.c \
        third_party/whisper/ggml-quants.c
# Android-specific source files
android:SOURCES += androidserialport.cpp

# Objective-C++ only for Apple platforms
ios|macx {
    SOURCES += iosshare.mm
}

# Non-iOS source files
!ios:SOURCES += serialambe.cpp serialmodem.cpp

# Objective-C source files for macOS and iOS
macx:OBJECTIVE_SOURCES += micpermission.mm ios_notifications.mm third_party/whisper/ggml-metal.m
ios:OBJECTIVE_SOURCES += micpermission.mm AudioSessionManager.mm ios_ble_ptt.mm
ios:HEADERS += ios_ble_ptt.h
ios:OBJECTIVE_SOURCES += ios_live_activity.mm ios_notifications.mm ios_speech_recognizer.mm third_party/whisper/ggml-metal.m
ios:OBJECTIVE_SOURCES += ReplayAacWriter.mm ios_replay_player.mm
ios:CONFIG += no_autoqmake
ios:QMAKE_CXXFLAGS += -fobjc-arc
ios:QMAKE_CXXFLAGS += -Wno-unnecessary-virtual-specifier
ios:QMAKE_CFLAGS += -Wno-unnecessary-virtual-specifier

# Live Activities / Dynamic Island require Swift compilation on iOS.
# We include LiveActivityManager.swift here so it is ALWAYS part of the generated Xcode target
# after running iOS qmake (no manual "Target Membership" re-adding each build).
#
# IMPORTANT:
# - Generate the Xcode project with the iOS qmake:
#   ./6.6.1/ios/bin/qmake ../DroidStar.pro
# - The Widget UI is NOT in this file anymore (moved out to avoid module conflicts).
ios:SOURCES += LiveActivityManager.swift
ios:SOURCES += DroidStarActivityAttributes.swift
ios:SOURCES += PttAppIntents.swift

# Xcode Swift build settings (qmake needs .name/.value objects; "KEY=VALUE" strings
# generate an empty SWIFT_VERSION and break the build after every qmake run)
ios:Q_SWIFT_VERSION.name = SWIFT_VERSION
ios:Q_SWIFT_VERSION.value = 5.0
ios:Q_CLANG_ENABLE_MODULES.name = CLANG_ENABLE_MODULES
ios:Q_CLANG_ENABLE_MODULES.value = YES
ios:Q_EMBED_SWIFT_STDLIB.name = ALWAYS_EMBED_SWIFT_STANDARD_LIBRARIES
ios:Q_EMBED_SWIFT_STDLIB.value = YES
ios:QMAKE_MAC_XCODE_SETTINGS += Q_SWIFT_VERSION Q_CLANG_ENABLE_MODULES Q_EMBED_SWIFT_STDLIB





resources.files = main.qml fontawesome-webfont.ttf \
                  qtquickcontrols2.conf \
                  images/aprs-symbols-24-0-2x.png \
                  images/aprs-symbols-24-1-2x.png \
                  images/droidstar.png \
                  images/droidstar_logo.png \
                  images/droidstar_logo_white.png \
                  ui2026/App2026.qml \
                  ui2026/theme/Tokens.qml \
                  ui2026/components/AppCard.qml \
                  ui2026/components/DrawerItem.qml \
                  ui2026/components/CollapsibleSection.qml \
                  ui2026/components/SearchableComboSheet.qml \
                  ui2026/components/AppTextField.qml \
                  ui2026/components/FormField.qml \
                  ui2026/components/ToggleRow.qml \
                  ui2026/components/ChipToggle.qml \
                  ui2026/components/SegmentedControl.qml \
                  ui2026/components/AppButton.qml \
                  ui2026/components/HeaderAction.qml \
                  ui2026/components/Toast.qml \
                  ui2026/components/DonateButtons.qml \
                  ui2026/components/TxButton.qml \
                  ui2026/components/AppDialog.qml \
                  ui2026/components/ChatAvatar.qml \
                  ui2026/components/ChatPill.qml \
                  ui2026/components/RoundIconButton.qml \
                  ui2026/components/ReplayPlayerBar.qml \
                  ui2026/components/PttButtonAddSheet.qml \
                  ui2026/components/AuthCheckSheet.qml \
                  ui2026/components/RecentTgSheet.qml \
                  ui2026/components/TxEdgeGlow.qml \
                  ui2026/pages/MainPage.qml \
                  ui2026/pages/SimplePage.qml \
                  ui2026/pages/ScanPage.qml \
                  ui2026/pages/MessagesPage.qml \
                  ui2026/pages/SettingsPage.qml \
                  ui2026/pages/QsoPage.qml \
                  ui2026/pages/NetsPage.qml \
                  ui2026/pages/LogPage.qml \
                  ui2026/pages/HostsPage.qml \
                  ui2026/pages/AboutPage.qml \
                  ui2026/components/HybridMeter.qml \
                  ui2026/components/CompactMeter.qml \
                  ui2026/components/ModeOrderSettings.qml \
                  ui2026/components/WavelogSettings.qml \
                  ui2026/components/WavelogLogButton.qml \
                  ui2026/components/AprsPanel.qml \
                  ui2026/components/AprsSymbolIcon.qml \
                  ui2026/components/LinkIcon.qml \
                  ui2026/components/CallsignLookupLinks.qml \
                  ui2026/components/CallsignLinksSettings.qml \
                  third_party/whisper/ggml-metal.metal \
                  third_party/sherpa-onnx/models/gtcrn_simple.onnx

resources.prefix = /$${TARGET}
RESOURCES += resources

# ---- UI translations (Qt i18n) ----
# The .ts files are compiled by lrelease at build time and embedded as
# :/i18n/droidstar_<code>.qm (independent of resources.prefix above), so they
# work on Windows, macOS, Android and iOS without deploying extra files.
# To add a language: create translations/droidstar_<code>.ts (lupdate), translate
# it, and add it to TRANSLATIONS below. LanguageManager offers a language in the
# Settings only when its .qm is embedded (see docs/i18n.md).
TRANSLATIONS = \
    translations/droidstar_de.ts \
    translations/droidstar_fr.ts \
    translations/droidstar_it.ts \
    translations/droidstar_es.ts \
    translations/droidstar_pl.ts \
    translations/droidstar_el.ts \
    translations/droidstar_cs.ts \
    translations/droidstar_da.ts \
    translations/droidstar_et.ts \
    translations/droidstar_sk.ts
CONFIG += lrelease embed_translations
QM_FILES_RESOURCE_PREFIX = /i18n
# Qt's own translations (qtbase_<code>.qm, standard dialogs) for the languages Qt ships,
# embedded under :/i18n as well so mobile builds get them without deployment.
RESOURCES += translations/qt/qt_translations.qrc

# Additional import path used to resolve QML modules in Qt Creator's code model
QML_IMPORT_PATH =

# Additional import path used to resolve QML modules just for Qt Quick Designer
QML_DESIGNER_IMPORT_PATH =

# Default rules for deployment.
qnx: target.path = /tmp/$${TARGET}/bin
else: unix:!android: target.path = /opt/$${TARGET}/bin
!isEmpty(target.path): INSTALLS += target

HEADERS += \
        CRCenc.h \
        DMRDefines.h \
        agc.h \
        aprssymbols.h \
        fmf.h \
        echolink.h \
        echolinkdirectory.h \
        modeconfig.h \
        sstvbackend.h \
        third_party/sstvaf/sstv_lib/sstv.h \
        third_party/sstvaf/sstv_lib/sstv_color.h \
        third_party/sstvaf/sstv_lib/sstv_demod.h \
        third_party/sstvaf/sstv_lib/sstv_modes.h \
        third_party/sstvaf/sstv_lib/sstv_osc.h \
        third_party/sstvaf/sstv_lib/sstv_vis.h \
        third_party/sstvaf/sstv_lib/sstvimagefit.h \
        third_party/sstvaf/sstv_lib/wefax.h \
        wavelog.h \
        callsignlinks.h \
        vuidupdater.h \
        LogHandler.h \
        AudioSessionManager.h \
        pttbuttonmanager.h \
        pttclassifier.h \
        Golay24128.h \
        M17Convolution.h \
        M17Defines.h \
        MMDVMDefines.h \
        SHA256.h \
        YSFConvolution.h \
        YSFFICH.h \
        AudioEnhancer.h \
        audioengine.h \
        cbptc19696.h \
        cgolay2087.h \
        chamming.h \
        crs129.h \
        dcs.h \
        DmrDataCodec.h \
        DmrSmsManager.h \
        dmr.h \
        droidstar.h \
        httpmanager.h \
        iax.h \
        iaxdefines.h \
        imbe_vocoder/aux_sub.h \
        imbe_vocoder/basic_op.h \
        imbe_vocoder/ch_decode.h \
        imbe_vocoder/ch_encode.h \
        imbe_vocoder/dc_rmv.h \
        imbe_vocoder/decode.h \
        imbe_vocoder/dsp_sub.h \
        imbe_vocoder/encode.h \
        imbe_vocoder/globals.h \
        imbe_vocoder/imbe.h \
        imbe_vocoder/imbe_vocoder.h \
        imbe_vocoder/imbe_vocoder_api.h \
        imbe_vocoder/imbe_vocoder_impl.h \
        imbe_vocoder/math_sub.h \
        imbe_vocoder/pe_lpf.h \
        imbe_vocoder/pitch_est.h \
        imbe_vocoder/pitch_ref.h \
        imbe_vocoder/qnt_sub.h \
        imbe_vocoder/rand_gen.h \
        imbe_vocoder/sa_decode.h \
        imbe_vocoder/sa_encode.h \
        imbe_vocoder/sa_enh.h \
        imbe_vocoder/tbls.h \
        imbe_vocoder/typedef.h \
        imbe_vocoder/typedefs.h \
        imbe_vocoder/uv_synt.h \
        imbe_vocoder/v_synt.h \
        imbe_vocoder/v_uv_det.h \
        m17.h \
        mode.h \
        nxdn.h \
        p25.h \
        ref.h \
        vocoder_plugin.h \
        xrf.h \
        ysf.h \
        LiveActivityQtBridge.h \
        ios_live_activity.h \
        QsoReplayCapture.h \
        QsoReplayEngine.h \
        QsoReplayPlayer.h \
        ReplayFileWriter.h \
        ios_replay_player.h \
        TranscriptionEngine.h \
        NetReminderManager.h \
        ios_notifications.h \
        ios_speech_recognizer.h \
        third_party/whisper/whisper.h \
        third_party/whisper/ggml.h \
        third_party/whisper/ggml-alloc.h \
        third_party/whisper/ggml-backend.h \
        third_party/whisper/ggml-backend-impl.h \
        third_party/whisper/ggml-impl.h \
        third_party/whisper/ggml-quants.h \
        third_party/whisper/ggml-metal.h

        SOURCES += \
            third_party/sstvaf/sstv_lib/sstvimagefit.cpp \

!contains(DEFINES, USE_EXTERNAL_CODEC2){
HEADERS += \
        codec2/codec2_api.h \
        codec2/codec2_internal.h \
        codec2/defines.h \
        codec2/kiss_fft.h \
        codec2/lpc.h \
        codec2/nlp.h \
        codec2/qbase.h \
        codec2/quantise.h
SOURCES += \
        codec2/codebooks.cpp \
        codec2/codec2.cpp \
        codec2/kiss_fft.cpp \
        codec2/lpc.cpp \
        codec2/nlp.cpp \
        codec2/pack.cpp \
        codec2/qbase.cpp \
        codec2/quantise.cpp
}
QT += network

HEADERS += \
    languagemanager.h \
    aprsgeo.h \
    aprsformat.h \
    aprsparser.h \
    aprsisclient.h \
    aprsstore.h \
    aprscontroller.h

SOURCES += \
    languagemanager.cpp \
    aprsparser.cpp \
    aprsisclient.cpp \
    aprsstore.cpp \
    aprscontroller.cpp
contains(DEFINES, USE_EXTERNAL_CODEC2){
LIBS += -lcodec2
}
!contains(DEFINES, VOCODER_PLUGIN){
HEADERS += \
        mbe/mbevocoder.h \
        mbe/vocoder_plugin.h \
        mbe/vocoder_plugin_api.h \
        mbe/vocoder_tables.h
SOURCES += \
        mbe/vocoder_plugin.cpp
}

android:HEADERS += androidserialport.h
macx:HEADERS += micpermission.h
!ios:HEADERS += serialambe.h serialmodem.h
android:ANDROID_VERSION_CODE = 79
android:QT_ANDROID_MIN_SDK_VERSION = 31

contains(ANDROID_TARGET_ARCH,armeabi-v7a) {
        ANDROID_PACKAGE_SOURCE_DIR = $$PWD/android
}

contains(ANDROID_TARGET_ARCH,arm64-v8a) {
        ANDROID_PACKAGE_SOURCE_DIR = $$PWD/android
}

# Emulator ABIs get the same manifest (permissions) as the ARM ABIs
contains(ANDROID_TARGET_ARCH,x86)|contains(ANDROID_TARGET_ARCH,x86_64) {
        ANDROID_PACKAGE_SOURCE_DIR = $$PWD/android
}

# Android build on Windows: qmake writes paths with spaces in Unix style
# ("Doridstar\ NEW" or 'Doridstar NEW'). make.exe from the NDK passes this
# on to cmd.exe, which understands neither -> clang reports
# "no such file or directory: 'NEW'" (after that moc and rcc fail too).
# Qt for Android does not support such paths; therefore an immediate clear
# message here instead of a cryptic compiler error.
android:equals(QMAKE_HOST.os, Windows) {
    contains(PWD, ".* .*")|contains(OUT_PWD, ".* .*") {
        error("Android build: project or build path contains a space ($$PWD). Please rename the folder, e.g. 'Doridstar NEW' -> 'DoridstarNEW', delete old build folders and run qmake again.")
    }
}

# OpenSSL for Android (HTTPS: host lists, FMF dashboard live.json).
# Without these libraries Qt reports "TLS initialization failed".
# Qt Creator: Settings -> Devices -> Android -> "Download OpenSSL"
# places them under <Android-SDK>/android_openssl. If the folder is missing,
# the build continues without OpenSSL (as before).
android {
    DS_OPENSSL_PRI = $$(ANDROID_SDK_ROOT)/android_openssl/openssl.pri
    !exists($$DS_OPENSSL_PRI): DS_OPENSSL_PRI = C:/Users/Basti/AppData/Local/Android/Sdk/android_openssl/openssl.pri
    exists($$DS_OPENSSL_PRI) {
        include($$DS_OPENSSL_PRI)
        message("Android: OpenSSL included from $$DS_OPENSSL_PRI")
    } else {
        message("Android: android_openssl not found - HTTPS (TLS) remains disabled in the app.")
    }
}

contains(DEFINES, USE_FLITE){
        LIBS += -lflite_cmu_us_slt -lflite_cmu_us_kal16 -lflite_cmu_us_awb -lflite_cmu_us_rms -lflite_usenglish -lflite_cmulex -lflite -lasound
}
contains(DEFINES, USE_MD380_VOCODER){
        LIBS += -lmd380_vocoder -Xlinker --section-start=.firmware=0x0800C000 -Xlinker  --section-start=.sram=0x20000
}
DISTFILES += \
    HybridMeter.qml \
    android/AndroidManifest.xml \
    android/build.gradle \
    android/src/main/java/SstvCameraActivity.java \
    android/src/main/java/SstvCameraBridge.java \
    ui2026/components/AprsPanel.qml \
    ui2026/components/AprsSymbolIcon.qml

# Windows: use zlib and Opus from MSYS2 (MinGW 64-bit) if installed there -
# otherwise compile the bundled sources (third_party/zlib and third_party/opus)
# directly. This way the project also builds without MSYS2.
win32 {
    MSYS2_MINGW64 = C:/msys64/mingw64
    exists($$MSYS2_MINGW64/include/zlib.h) {
        INCLUDEPATH += $$MSYS2_MINGW64/include
        LIBS += -L$$MSYS2_MINGW64/lib -lz
    } else {
        include(third_party/zlib/zlib.pri)
    }
    exists($$MSYS2_MINGW64/include/opus/opus.h):!opus_vendored {
        INCLUDEPATH += $$MSYS2_MINGW64/include
        LIBS += -L$$MSYS2_MINGW64/lib -lopus
    } else {
        CONFIG += opus_vendored
    }
}

# ----
# Opus / zlib for Android and Linux
# ----
# Android: The NDK does not ship Opus -> the bundled Opus sources
# (third_party/opus, Opus 1.5.2, BSD) are compiled in directly.
# Applies to all ABIs (arm64-v8a, armeabi-v7a, x86, x86_64).
# With "CONFIG+=opus_vendored" the bundled Opus build can also be forced
# on other platforms (e.g. Linux for testing).
android|opus_vendored {
    include(third_party/opus/opus.pri)
}
# zlib is part of the Android NDK (needed by httpmanager.cpp)
android: LIBS += -lz

# Linux desktop: system libraries (packages libopus-dev, zlib1g-dev)
linux:!android {
    !opus_vendored: LIBS += -lopus
    LIBS += -lz
    # third_party/whisper/ggml.c needs _GNU_SOURCE on Linux/glibc
    # (CPU_ALLOC/CPU_SET_S) ...
    QMAKE_CFLAGS += -D_GNU_SOURCE
    # ... and on x86_64 at least SSE3, so that <immintrin.h> gets included
    # (_mm_pause). Every x86_64 CPU has had SSE3 since around 2005.
    contains(QT_ARCH, x86_64): QMAKE_CFLAGS += -msse3
}
INCLUDEPATH += third_party/sstvaf/sstv_lib
# EchoLink: GSM 06.10 (libgsm) as source code
include(third_party/gsm/gsm.pri)
SOURCES += sstvbackend.cpp