#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQuickStyle>
#include <QIcon>
#include <QQmlContext>
#include "droidstar.h"
#include "dmr.h"  // Ensure this is the correct include for your DMR class
#include <QSharedPointer>
#include "vuidupdater.h"  // Include the new header
#include "LogHandler.h"
#include "AudioSessionManager.h"
#include "LiveActivityQtBridge.h"
#include "TranscriptionEngine.h"
#include "NetReminderManager.h"
#include "DmrSmsManager.h"
#include "pttbuttonmanager.h"
#include "QsoReplayEngine.h"
#include "QsoReplayPlayer.h"
#include "modeconfig.h"
#include "wavelog.h"
#include "callsignlinks.h"
#include <QApplication>
#include <QVideoFrame>
#include "aprscontroller.h"
#include "languagemanager.h"
#include <QQmlContext>



int main(int argc, char *argv[])
{
    QApplication app(argc, argv);
    QCoreApplication::setOrganizationName(QStringLiteral("dudetronics"));
    QCoreApplication::setOrganizationDomain(QStringLiteral("dudetronics.org"));
    QCoreApplication::setApplicationName(QStringLiteral("droidstar"));
    // Use Material styling for a modern dark UI (Fusion defaults to a light palette).
    QQuickStyle::setStyle("Material");
    // QRC icon (registered via `DroidStar.pro` resources.files)
    app.setWindowIcon(QIcon(":/DroidStar/images/droidstar.png"));

    // Register DroidStar type
    qmlRegisterType<DroidStar>("org.dudetronics.droidstar", 1, 0, "DroidStar");

    QQmlApplicationEngine engine;

    // UI language (instant switching without restart, persisted in QSettings).
    // Installed before any QML is loaded so the first frame is already translated.
    LanguageManager languageManager;
    languageManager.attachEngine(&engine);
    languageManager.loadInitialLanguage();
    engine.rootContext()->setContextProperty("languageManager", &languageManager);

    AprsController aprs;
    engine.rootContext()->setContextProperty("aprs", &aprs);

    // Local RX transcription engine & Ham Net Reminder manager
    TranscriptionEngine transcriptionEngine;
    engine.rootContext()->setContextProperty("transcriptionEngine", &transcriptionEngine);

    NetReminderManager netReminderManager;
    engine.rootContext()->setContextProperty("netReminderManager", &netReminderManager);

    // QSO Replay engine. Declared before DroidStar so it outlives every Mode/AudioEngine that taps
    // into it (the capture ring itself is static storage, see QsoReplayCapture.h).
    QsoReplayEngine replayEngine;
    engine.rootContext()->setContextProperty("replayEngine", &replayEngine);

    // Create an instance of DroidStar
    DroidStar droidStarInstance;

    // Expose the DroidStar instance to QML as a context property
    engine.rootContext()->setContextProperty("droidStar", &droidStarInstance);

    // Hardware PTT buttons (headset media button, Bluetooth LE buttons, keyboard-type buttons).
    // Declared after DroidStar so it is torn down first and its native callbacks are gone
    // before the audio session and modes go away.
    PttButtonManager pttButtons;
    engine.rootContext()->setContextProperty("pttButtons", &pttButtons);

    // QSO Replay playback. Declared after DroidStar (torn down first) so the native player is
    // released before the audio session goes away.
    QsoReplayPlayer replayPlayer(&replayEngine);
    engine.rootContext()->setContextProperty("replayPlayer", &replayPlayer);

    // Expose instances to QML
    VUIDUpdater vuidUpdater;
    engine.rootContext()->setContextProperty("vuidUpdater", &vuidUpdater);

    DmrSmsManager smsManager(&droidStarInstance, &vuidUpdater);
    engine.rootContext()->setContextProperty("smsManager", &smsManager);

    LogHandler logHandler;
    engine.rootContext()->setContextProperty("logHandler", &logHandler);
    replayEngine.attachLogHandler(&logHandler);
    replayEngine.start();

    // iOS Dynamic Island / Live Activity bridge (no-op on non-iOS)
    LiveActivityQtBridge liveActivity;
    engine.rootContext()->setContextProperty("liveActivity", &liveActivity);

    // Mode selection/order (Settings -> Modes)
    ModeConfig modeConfig;
    engine.rootContext()->setContextProperty("modeConfig", &modeConfig);

    // Wavelog logbook connection (Settings -> Login \ Wavelog)
    WavelogClient wavelogClient;
    engine.rootContext()->setContextProperty("wavelogClient", &wavelogClient);

    // Callsign links (QRZ.com, HamQTH, custom) including automatic logo retrieval
    CallsignLinks callsignLinks;
    engine.rootContext()->setContextProperty("callsignLinks", &callsignLinks);




    // Check for FLITE support
#ifdef USE_FLITE
    engine.rootContext()->setContextProperty("USE_FLITE", QVariant(true));
#else
    engine.rootContext()->setContextProperty("USE_FLITE", QVariant(false));
#endif

    // C++-provided status strings are translated when read; re-notify QML after a language switch
    // so bindings re-read them (QQmlEngine::retranslate() only refreshes qsTr() bindings).
    QObject::connect(&languageManager, &LanguageManager::languageChanged, &aprs, [&aprs]() {
        emit aprs.stateChanged();
        emit aprs.gpsChanged();
    });
    QObject::connect(&languageManager, &LanguageManager::languageChanged,
                     &transcriptionEngine, &TranscriptionEngine::retranslateStatus);
    QObject::connect(&languageManager, &LanguageManager::languageChanged,
                     &wavelogClient, &WavelogClient::retranslateStatus);
    QObject::connect(&languageManager, &LanguageManager::languageChanged,
                     &callsignLinks, &CallsignLinks::retranslateStatus);
    QObject::connect(&languageManager, &LanguageManager::languageChanged,
                     &pttButtons, &PttButtonManager::retranslateStatus);

    // Load the main QML file
    const QUrl url(u"qrc:/DroidStar/main.qml"_qs);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreated,
                     &app, [url](QObject *obj, const QUrl &objUrl) {
                         if (!obj && url == objUrl)
                             QCoreApplication::exit(-1);
                     }, Qt::QueuedConnection);
    engine.load(url);


    return app.exec();

}
