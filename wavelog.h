// Wavelog-Anbindung (API v1): Login-Test, Stationsprofile, QSO-Upload als ADIF.
// Einstellungen in QSettings: wavelog_url, wavelog_key, wavelog_station_id,
// wavelog_station_name, wavelog_band, wavelog_freq, wavelog_rst.
// Der API-Key wird nie geloggt oder an QML zurueckgegeben.
#ifndef WAVELOG_H
#define WAVELOG_H

#include <QObject>
#include <QHash>
#include <QDateTime>
#include <QPointer>
#include <QVariantList>
#include <QVariantMap>
#include <functional>

class QNetworkAccessManager;
class QNetworkReply;

class WavelogClient : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString url READ url NOTIFY settingsChanged)
    Q_PROPERTY(bool apiKeySet READ apiKeySet NOTIFY settingsChanged)
    Q_PROPERTY(QString stationId READ stationId NOTIFY settingsChanged)
    Q_PROPERTY(QString stationName READ stationName NOTIFY settingsChanged)
    Q_PROPERTY(QString band READ band NOTIFY settingsChanged)
    Q_PROPERTY(QString freq READ freq NOTIFY settingsChanged)
    Q_PROPERTY(QString rstDefault READ rstDefault NOTIFY settingsChanged)
    // URL + Key + Station gespeichert -> Loggen moeglich
    Q_PROPERTY(bool loggedIn READ loggedIn NOTIFY settingsChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(QString statusText READ statusText NOTIFY statusTextChanged)
    Q_PROPERTY(QVariantList stations READ stations NOTIFY stationsChanged)

public:
    explicit WavelogClient(QObject *parent = nullptr);

    QString url() const { return m_url; }
    bool apiKeySet() const { return !m_key.isEmpty(); }
    QString stationId() const { return m_stationId; }
    QString stationName() const { return m_stationName; }
    QString band() const { return m_band; }
    QString freq() const { return m_freq; }
    QString rstDefault() const { return m_rst; }
    bool loggedIn() const { return !m_url.isEmpty() && !m_key.isEmpty() && !m_stationId.isEmpty(); }
    bool busy() const { return m_busy > 0; }
    QString statusText() const { return m_status; }
    QVariantList stations() const { return m_stations; }

    // Prueft URL + Key ueber /api/auth. Leerer Key = gespeicherten Key verwenden.
    // Bei Erfolg werden die Stationsprofile automatisch geladen.
    Q_INVOKABLE void testLogin(const QString &url, const QString &key);
    Q_INVOKABLE void fetchStations();
    // Leerer Key = gespeicherten Key behalten
    Q_INVOKABLE void save(const QString &url, const QString &key, const QString &stationId,
                          const QString &stationName, const QString &band, const QString &freq,
                          const QString &rst);
    Q_INVOKABLE void logout();
    // Rebuilds a tr() status text after a UI language switch (connected in main.cpp).
    Q_INVOKABLE void retranslateStatus();

    Q_INVOKABLE void logQso(const QString &call, const QString &mode, const QString &band,
                            const QString &freqMHz, const QString &rstSent, const QString &rstRcvd,
                            const QString &comment);
    // Wie logQso, aber ohne 10-Minuten-Doppel-Log-Schutz
    Q_INVOKABLE void logQsoForce(const QString &call, const QString &mode, const QString &band,
                                 const QString &freqMHz, const QString &rstSent, const QString &rstRcvd,
                                 const QString &comment);

    // Hilfsfunktionen (auch fuer QML)
    Q_INVOKABLE static QString normalizeUrl(const QString &url);
    Q_INVOKABLE static QString cleanCallsign(const QString &raw);
    Q_INVOKABLE static bool isValidCallsign(const QString &call);
    // {"mode": ADIF-MODE, "submode": ADIF-SUBMODE oder "", "label": Anzeige}
    Q_INVOKABLE static QVariantMap adifModeFor(const QString &droidstarMode);
    Q_INVOKABLE static QString bandForFreq(double mhz);
    // Sekunden seit dem letzten erfolgreichen Log dieses Calls, -1 = nie / ueber 10 min
    Q_INVOKABLE int secondsSinceLogged(const QString &call) const;
    static QString buildAdif(const QList<QPair<QString, QString>> &fields);

signals:
    void settingsChanged();
    void busyChanged();
    void statusTextChanged();
    void stationsChanged();
    void loginResult(bool ok, const QString &rights, const QString &message);
    void stationsResult(bool ok, const QString &message);
    void qsoLogged(const QString &call, const QString &message);
    void qsoFailed(const QString &call, const QString &message);

private:
    void doLog(const QString &call, const QString &mode, const QString &band, const QString &freqMHz,
               const QString &rstSent, const QString &rstRcvd, const QString &comment, bool force);
    void setStatus(const QString &s);                   // fixed text (e.g. network error)
    void setStatusTr(std::function<QString()> fn);      // tr() text, rebuilt on language switch
    void applyStatus(const QString &s);
    void beginBusy();
    void endBusy();
    QString activeUrl() const;
    QString activeKey() const;
    static QString networkErrorText(QNetworkReply *reply, const QByteArray &body);

    QNetworkAccessManager *m_nam = nullptr;
    QString m_url, m_key, m_stationId, m_stationName, m_band, m_freq, m_rst;
    // Zugangsdaten aus "Verbindung testen", noch nicht gespeichert
    QString m_pendingUrl, m_pendingKey;
    QVariantList m_stations;
    QString m_status;
    std::function<QString()> m_statusFn;
    int m_busy = 0;
    QHash<QString, QDateTime> m_lastLogged;
};

#endif // WAVELOG_H
