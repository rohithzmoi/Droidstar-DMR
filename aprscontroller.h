#pragma once
// APRS session (port of AprsSession.kt): start with own position, filter
// r/lat/lon/km (clamp 1..500), beacon pending until connected + 10-s tick,
// messages only to own calls, ACK, retry every 12 s max. 6 attempts, QRT.
// Motion beaconing, interval automation, GPS tracking, symbol catalog.

#include <QObject>
#include <QTimer>
#include <QVariantList>
#include <QStringList>
#include <QGeoPositionInfoSource>
#include <QGeoPositionInfo>
#include "aprsisclient.h"
#include "aprsstore.h"

class AprsController : public QObject {
    Q_OBJECT

    // ── State ──
    Q_PROPERTY(bool running READ running NOTIFY stateChanged)
    // as connLevel() in the original: -1 off, 0 disconnected, 1 connected (unverified), 2 verified
    Q_PROPERTY(int connState READ connState NOTIFY stateChanged)
    Q_PROPERTY(QString statusText READ statusText NOTIFY stateChanged)
    Q_PROPERTY(QVariantList stations READ stations NOTIFY stationsChanged)
    Q_PROPERTY(QVariantList messages READ messages NOTIFY messagesChanged)

    // ── Beacon intervals ──
    Q_PROPERTY(int beaconIntervalSec READ beaconIntervalSec
                   WRITE setBeaconIntervalSec NOTIFY stateChanged)
    Q_PROPERTY(bool beaconIntervalAuto READ beaconIntervalAuto
                   WRITE setBeaconIntervalAuto NOTIFY beaconIntervalAutoChanged)
    Q_PROPERTY(int beaconMoveIntervalSec READ beaconMoveIntervalSec
                   WRITE setBeaconMoveIntervalSec NOTIFY stateChanged)
    Q_PROPERTY(int beaconMoveDistM READ beaconMoveDistM
                   WRITE setBeaconMoveDistM NOTIFY stateChanged)

    // ── Beacon text / symbol / QRT ──
    Q_PROPERTY(QString beaconComment READ beaconComment
                   WRITE setBeaconComment NOTIFY beaconCommentChanged)
    Q_PROPERTY(QString aprsSymbol READ aprsSymbol
                   WRITE setAprsSymbol NOTIFY aprsSymbolChanged)
    Q_PROPERTY(QString qrtText READ qrtText
                   WRITE setQrtText NOTIFY qrtTextChanged)

    // ── Symbol catalog ──
    Q_PROPERTY(QVariantList symbolCatalog READ symbolCatalog NOTIFY symbolsChanged)
    Q_PROPERTY(QVariantList symbolList READ symbolList NOTIFY symbolsChanged)

    // ── GPS tracking ──
    Q_PROPERTY(bool aprsUseGps READ aprsUseGps
                   WRITE setAprsUseGps NOTIFY aprsUseGpsChanged)
    Q_PROPERTY(bool gpsFix READ gpsFix NOTIFY gpsChanged)
    Q_PROPERTY(QString gpsStatus READ gpsStatus NOTIFY gpsChanged)

public:
    explicit AprsController(QObject *parent = nullptr);

    // ── Inline getters (no cpp definition for these!) ──
    bool running() const { return m_running; }
    int connState() const { return m_connState; }
    QVariantList stations() const { return m_stations; }
    QVariantList messages() const { return m_messages; }
    int beaconIntervalSec() const { return m_beaconIntervalSec; }
    int beaconMoveIntervalSec() const { return m_beaconMoveIntervalSec; }
    int beaconMoveDistM() const { return m_beaconMoveDistM; }
    bool aprsUseGps() const { return m_useGps; }
    bool gpsFix() const { return m_gpsFix; }
    QString gpsStatus() const;   // translated on read (see setGpsStatus)
    bool routeActive() const { return m_routeActive; }
    Q_INVOKABLE void setRouteActive(bool on);

    // ── implemented in the .cpp ──
    QString statusText() const;
    bool beaconIntervalAuto() const;
    void setBeaconIntervalSec(int sec);
    void setBeaconIntervalAuto(bool on);
    void setBeaconMoveIntervalSec(int sec);
    void setBeaconMoveDistM(int m);
    void setAprsUseGps(bool on);
    QString beaconComment() const;
    void setBeaconComment(const QString &v);
    QString aprsSymbol() const;
    void setAprsSymbol(const QString &v);
    QString qrtText() const;
    void setQrtText(const QString &v);

    Q_PROPERTY(bool routeActive READ routeActive WRITE setRouteActive NOTIFY routeActiveChanged)

    // ── callable from QML ──
    Q_INVOKABLE void start(double lat, double lon, const QString &call,
                           int rangeKm = 80, int aprsSsid = -1,
                           const QString &manualPass = QString());
    Q_INVOKABLE void stop();
    Q_INVOKABLE void updatePosition(double lat, double lon);   // update the filter live
    Q_INVOKABLE void beaconNow();
    Q_INVOKABLE void sendQrt();
    Q_INVOKABLE void sendMessage(const QString &to, const QString &text);
    Q_INVOKABLE void clearMessages();
    Q_INVOKABLE void setRangeKm(int km);
    // manage the symbol catalog
    Q_INVOKABLE void symbolMove(const QString &key, int delta);      // ▲/▼
    Q_INVOKABLE void symbolSetEnabled(const QString &key, bool on);  // switch
    Q_INVOKABLE void symbolSetAllEnabled(bool on);                   // all on/off
    Q_INVOKABLE void symbolReset();                    // default

signals:
    void stateChanged();
    void stationsChanged();
    void messagesChanged();
    void logMessage(const QString &msg);
    void beaconCommentChanged();
    void aprsSymbolChanged();
    void qrtTextChanged();
    void beaconIntervalAutoChanged();
    void symbolsChanged();
    void aprsUseGpsChanged();
    void gpsChanged();
    void routeActiveChanged();
    void rawLine(const QString &line);

private slots:
    void onPositionUpdated(const QGeoPositionInfo &info);

private:
    // ── implemented in the .cpp ──
    void handleLine(const QString &line);
    void handlePosition(const AprsPacket &p);
    void handleMessage(const AprsPacket &p);
    void appendMessage(const QString &peer, const QString &text, bool incoming,
                       const QString &msgNo = QString());
    void markAcked(const QString &peer, const QString &msgNo);
    void refreshStations();
    QString filterString() const;
    QVariantList symbolCatalog() const;
    QVariantList symbolList() const;
    void loadSymbolPrefs();
    void saveSymbolPrefs();
    void ensureGpsSource();
    void startGps();
    void stopGps();
    bool gpsUsable() const;
    int effectiveIntervalSec() const;
    void applySymbol(const QString &twoChars);

    static double distanceMeters(double lat1, double lon1, double lat2, double lon2);
    static QString defaultSymbolForSsid(int ssid);

    // ── Members ──
    AprsIsClient m_client;
    AprsStore m_store;
    QTimer m_tickTimer;                    // 10-s tick as in the original
    QTimer m_retryTimer;                   // 12-s message retry

    bool m_running = false;
    int m_connState = -1;

    bool m_beaconIntervalAuto = true;
    int m_beaconIntervalSec = 900;         // 15 min timer beacon (manual)
    int m_beaconMoveIntervalSec = 20;      // beacon interval while moving
    int m_beaconMoveDistM = 50;            // motion threshold in meters
    qint64 m_lastBeaconMs = 0;
    double m_lastBeaconLat = 0.0;
    double m_lastBeaconLon = 0.0;
    bool m_movedSinceBeacon = false;
    bool m_beaconPending = false;

    double m_lat = 0.0, m_lon = 0.0;
    int m_rangeKm = 80;
    QString m_loginCall;                   // possibly with APRS SSID
    QString m_baseCall;                    // without SSID (passcode)
    QChar m_symTable = '/';
    QChar m_symCode = '>';                 // car symbol

    QVariantList m_stations;
    QVariantList m_messages;               // {peer, text, incoming, msgNo, acked, failed, at}
    QList<QVariantMap> m_pending;          // outgoing, waiting for ACK
    int m_msgCounter = 0;

    QString m_beaconComment;
    QString m_qrtText;
    QString m_aprsSymbol;                  // empty = automatic from SSID
    int m_ssidFromSymbol = 0;              // derived from the beacon symbol

    QStringList m_symbolOrder;             // catalog keys in the chosen order
    QStringList m_symbolsOff;              // keys disabled among them

    // ── GPS ──
    QGeoPositionInfoSource *m_gpsSource = nullptr;
    bool m_useGps = false;
    bool m_gpsFix = false;
    double m_gpsLat = 0.0;
    double m_gpsLon = 0.0;
    qint64 m_gpsFixMs = 0;
    void setGpsStatus(const char *source, const QString &a1 = QString(), const QString &a2 = QString());
    QString m_gpsStatusSource;   // untranslated, marked with QT_TR_NOOP
    QString m_gpsStatusArg1;
    QString m_gpsStatusArg2;
    bool m_routeActive = false;
};