#include "wavelog.h"

#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QRegularExpression>
#include <QSettings>
#include <QUrl>

static const int kDupeWindowSecs = 10 * 60;
static const int kTimeoutMs = 15000;

WavelogClient::WavelogClient(QObject *parent)
    : QObject(parent), m_nam(new QNetworkAccessManager(this))
{
    QSettings s;
    m_url = s.value("wavelog_url").toString();
    m_key = s.value("wavelog_key").toString();
    m_stationId = s.value("wavelog_station_id").toString();
    m_stationName = s.value("wavelog_station_name").toString();
    m_band = s.value("wavelog_band", "2m").toString();
    m_freq = s.value("wavelog_freq", "144.500").toString();
    m_rst = s.value("wavelog_rst", "59").toString();
}

// ---- helpers

QString WavelogClient::normalizeUrl(const QString &input)
{
    QString u = input.trimmed();
    if (u.isEmpty()) return QString();
    if (!u.contains(QStringLiteral("://"))) u.prepend(QStringLiteral("https://"));
    // Alles ab index.php abschneiden (z. B. ".../index.php/dashboard")
    const int idx = u.indexOf(QStringLiteral("index.php"), 0, Qt::CaseInsensitive);
    if (idx >= 0) u.truncate(idx);
    while (u.endsWith('/')) u.chop(1);
    return u + QStringLiteral("/index.php/");
}

QString WavelogClient::cleanCallsign(const QString &raw)
{
    QString c = raw.trimmed().toUpper();
    // nur das erste Wort (manche Modi haengen Namen an)
    const int sp = c.indexOf(QRegularExpression(QStringLiteral("\\s")));
    if (sp > 0) c.truncate(sp);
    // Client-Suffix nach Bindestrich entfernen: DL1NGH-AP2 -> DL1NGH, DL1NGH/P-AP2 -> DL1NGH/P
    const int dash = c.indexOf('-');
    if (dash > 0) c.truncate(dash);
    c.replace(QChar(0x00D8), QChar('0'));   // Ø -> 0
    while (c.endsWith('/')) c.chop(1);
    return c;
}

bool WavelogClient::isValidCallsign(const QString &call)
{
    // grob: 3-15 Zeichen, A-Z/0-9/'/', mind. eine Ziffer und ein Buchstabe
    static const QRegularExpression re(QStringLiteral("^[A-Z0-9/]{3,15}$"));
    static const QRegularExpression digit(QStringLiteral("[0-9]"));
    static const QRegularExpression letter(QStringLiteral("[A-Z]"));
    return re.match(call).hasMatch() && call.contains(digit) && call.contains(letter);
}

QVariantMap WavelogClient::adifModeFor(const QString &droidstarMode)
{
    // ADIF 3.1.6: DIGITALVOICE mit Submodes C4FM, DMR, DSTAR, FREEDV, M17.
    // P25 und NXDN haben keinen eigenen ADIF-Submode -> DIGITALVOICE ohne Submode
    // (Protokoll steht im Kommentar).
    const QString m = droidstarMode.trimmed().toUpper();
    QString mode = QStringLiteral("DIGITALVOICE"), sub;
    if (m == "FMF" || m == "IAX") mode = QStringLiteral("FM");
    else if (m == "DMR") sub = QStringLiteral("DMR");
    else if (m == "YSF" || m == "FCS") sub = QStringLiteral("C4FM");
    else if (m == "REF" || m == "DCS" || m == "XRF") sub = QStringLiteral("DSTAR");
    else if (m == "M17") sub = QStringLiteral("M17");
    QVariantMap r;
    r["mode"] = mode;
    r["submode"] = sub;
    r["label"] = sub.isEmpty() ? mode : mode + "/" + sub;
    return r;
}

QString WavelogClient::bandForFreq(double f)
{
    struct B { double lo, hi; const char *name; };
    static const B bands[] = {
        {1.8, 2.0, "160m"}, {3.5, 4.0, "80m"}, {5.06, 5.45, "60m"}, {7.0, 7.3, "40m"},
        {10.1, 10.15, "30m"}, {14.0, 14.35, "20m"}, {18.068, 18.168, "17m"}, {21.0, 21.45, "15m"},
        {24.89, 24.99, "12m"}, {28.0, 29.7, "10m"}, {50.0, 54.0, "6m"}, {70.0, 71.0, "4m"},
        {144.0, 148.0, "2m"}, {222.0, 225.0, "1.25m"}, {420.0, 450.0, "70cm"}, {902.0, 928.0, "33cm"},
        {1240.0, 1300.0, "23cm"}, {2300.0, 2450.0, "13cm"}};
    for (const B &b : bands)
        if (f >= b.lo && f <= b.hi) return QString::fromLatin1(b.name);
    return QString();
}

QString WavelogClient::buildAdif(const QList<QPair<QString, QString>> &fields)
{
    // ADIF-Laengenangabe = Anzahl Bytes (UTF-8), nicht Zeichen
    QString out;
    for (const auto &f : fields) {
        if (f.second.isEmpty()) continue;
        out += QStringLiteral("<%1:%2>%3").arg(f.first).arg(f.second.toUtf8().size()).arg(f.second);
    }
    return out + QStringLiteral("<​eor>");
}

int WavelogClient::secondsSinceLogged(const QString &call) const
{
    const auto it = m_lastLogged.constFind(cleanCallsign(call));
    if (it == m_lastLogged.constEnd()) return -1;
    const qint64 s = it.value().secsTo(QDateTime::currentDateTimeUtc());
    return (s >= 0 && s < kDupeWindowSecs) ? int(s) : -1;
}

void WavelogClient::setStatusTr(std::function<QString()> fn)
{
    m_statusFn = std::move(fn);
    applyStatus(m_statusFn ? m_statusFn() : QString());
}

void WavelogClient::retranslateStatus()
{
    // Texts built with tr() are rebuilt after a UI language switch; server/network
    // messages (setStatus) are kept as received.
    if (m_statusFn)
        applyStatus(m_statusFn());
}

void WavelogClient::setStatus(const QString &s)
{
    m_statusFn = nullptr;
    applyStatus(s);
}

void WavelogClient::applyStatus(const QString &s)
{
    if (m_status == s) return;
    m_status = s;
    emit statusTextChanged();
}

void WavelogClient::beginBusy() { if (m_busy++ == 0) emit busyChanged(); }
void WavelogClient::endBusy() { if (m_busy > 0 && --m_busy == 0) emit busyChanged(); }

QString WavelogClient::activeUrl() const { return m_pendingUrl.isEmpty() ? m_url : m_pendingUrl; }
QString WavelogClient::activeKey() const { return m_pendingKey.isEmpty() ? m_key : m_pendingKey; }

QString WavelogClient::networkErrorText(QNetworkReply *reply, const QByteArray &body)
{
    const int http = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
    QString reason;
    const QJsonObject o = QJsonDocument::fromJson(body).object();
    if (o.contains("reason")) reason = o.value("reason").toString();
    else if (o.contains("message")) reason = o.value("message").toString();
    else if (o.value("messages").isArray()) {
        QStringList parts;
        for (const auto &v : o.value("messages").toArray())
            if (!v.toString().trimmed().isEmpty()) parts << v.toString().trimmed();
        reason = parts.join(' ');
    }
    reason.remove(QRegularExpression(QStringLiteral("<[^>]*>")));   // HTML aus Wavelog-Meldungen
    reason = reason.simplified();

    if (http == 401) {
        if (reason.contains("station", Qt::CaseInsensitive))
            return QObject::tr("Station profile does not belong to this API key.");
        return QObject::tr("API key invalid or disabled.");
    }
    if (http == 403) return QObject::tr("API key has no write permission – create a \"read & write\" (rw) key in Wavelog.");
    if (http == 404) return QObject::tr("Wavelog API not found (HTTP 404) – check the URL.");
    if (http >= 400) {
        if (reason.contains("dupe", Qt::CaseInsensitive) || reason.contains("duplicate", Qt::CaseInsensitive))
            return QObject::tr("QSO is already in the log (duplicate).");
        return QObject::tr("Wavelog error (HTTP %1)%2").arg(http).arg(reason.isEmpty() ? QString() : ": " + reason);
    }
    switch (reply->error()) {
    case QNetworkReply::HostNotFoundError: return QObject::tr("Server not found – check the URL.");
    case QNetworkReply::ConnectionRefusedError: return QObject::tr("Connection refused.");
    case QNetworkReply::OperationCanceledError:
    case QNetworkReply::TimeoutError: return QObject::tr("Timeout – server is not responding.");
    case QNetworkReply::SslHandshakeFailedError: return QObject::tr("SSL/TLS error – check the server certificate.");
    default: break;
    }
    return QObject::tr("Network error: %1").arg(reply->errorString());
}

// ---- API

void WavelogClient::testLogin(const QString &url, const QString &key)
{
    const QString base = normalizeUrl(url);
    const QString k = key.trimmed().isEmpty() ? m_key : key.trimmed();
    if (base.isEmpty()) { setStatusTr([] { return tr("Please enter the Wavelog URL."); }); emit loginResult(false, {}, m_status); return; }
    if (k.isEmpty()) { setStatusTr([] { return tr("Please enter the API key."); }); emit loginResult(false, {}, m_status); return; }
    m_pendingUrl = base;
    m_pendingKey = k;

    QNetworkRequest req(QUrl(base + "api/auth/" + QString::fromLatin1(QUrl::toPercentEncoding(k))));
    req.setTransferTimeout(kTimeoutMs);
    req.setRawHeader("Accept", "application/json, text/xml");
    setStatusTr([] { return tr("Checking connection …"); });
    beginBusy();
    QNetworkReply *reply = m_nam->get(req);
    connect(reply, &QNetworkReply::finished, this, [this, reply]() {
        reply->deleteLater();
        endBusy();
        const QByteArray body = reply->readAll();
        if (reply->error() != QNetworkReply::NoError) {
            setStatus(networkErrorText(reply, body));
            emit loginResult(false, {}, m_status);
            return;
        }
        // /api/auth liefert XML (<status>Valid</status><rights>rw</rights>),
        // neuere/abgeleitete Endpunkte JSON ({"status":"valid","rights":"rw"}).
        QString status, rights;
        const QJsonObject o = QJsonDocument::fromJson(body).object();
        if (!o.isEmpty()) {
            status = o.value("status").toString();
            rights = o.value("rights").toString();
        } else {
            const QString t = QString::fromUtf8(body);
            QRegularExpressionMatch m = QRegularExpression(QStringLiteral("<status>\\s*([^<]*)</status>"),
                    QRegularExpression::CaseInsensitiveOption).match(t);
            if (m.hasMatch()) status = m.captured(1).trimmed();
            m = QRegularExpression(QStringLiteral("<rights>\\s*([^<]*)</rights>"),
                    QRegularExpression::CaseInsensitiveOption).match(t);
            if (m.hasMatch()) rights = m.captured(1).trimmed();
        }
        if (status.compare("valid", Qt::CaseInsensitive) != 0) {
            setStatusTr([] { return tr("API key invalid or disabled."); });
            emit loginResult(false, {}, m_status);
            return;
        }
        if (!rights.contains('w', Qt::CaseInsensitive)) {
            setStatusTr([] { return tr("Key valid, but read-only (r). Logging requires an rw key."); });
            emit loginResult(false, rights, m_status);
            return;
        }
        setStatusTr([rights] { return tr("Connection OK (rights: %1). Loading station profiles …").arg(rights); });
        emit loginResult(true, rights, m_status);
        fetchStations();
    });
}

void WavelogClient::fetchStations()
{
    const QString base = activeUrl();
    const QString k = activeKey();
    if (base.isEmpty() || k.isEmpty()) {
        setStatusTr([] { return tr("Please enter URL and API key first."); });
        emit stationsResult(false, m_status);
        return;
    }
    QNetworkRequest req(QUrl(base + "api/station_info/" + QString::fromLatin1(QUrl::toPercentEncoding(k))));
    req.setTransferTimeout(kTimeoutMs);
    req.setRawHeader("Accept", "application/json");
    beginBusy();
    QNetworkReply *reply = m_nam->get(req);
    connect(reply, &QNetworkReply::finished, this, [this, reply]() {
        reply->deleteLater();
        endBusy();
        const QByteArray body = reply->readAll();
        if (reply->error() != QNetworkReply::NoError) {
            setStatus(networkErrorText(reply, body));
            emit stationsResult(false, m_status);
            return;
        }
        const QJsonDocument doc = QJsonDocument::fromJson(body);
        if (!doc.isArray()) {
            setStatusTr([] { return tr("Unexpected response while loading station profiles."); });
            emit stationsResult(false, m_status);
            return;
        }
        m_stations.clear();
        for (const auto &v : doc.array()) {
            const QJsonObject o = v.toObject();
            QVariantMap st;
            st["id"] = o.value("station_id").toVariant().toString();
            st["name"] = o.value("station_profile_name").toString();
            st["callsign"] = o.value("station_callsign").toString();
            st["active"] = o.value("station_active").toVariant().toString() == "1";
            st["label"] = QStringLiteral("%1 – %2 (ID %3)")
                    .arg(st["callsign"].toString(), st["name"].toString(), st["id"].toString());
            m_stations << st;
        }
        emit stationsChanged();
        if (m_stations.isEmpty()) {
            setStatusTr([] { return tr("No station profiles found – create a station profile in Wavelog first."); });
        } else {
            const int n = int(m_stations.size());
            setStatusTr([n] { return tr("%n station profile(s) loaded. Select a profile and save.", "", n); });
        }
        emit stationsResult(!m_stations.isEmpty(), m_status);
    });
}

void WavelogClient::save(const QString &url, const QString &key, const QString &stationId,
                    const QString &stationName, const QString &band, const QString &freq,
                    const QString &rst)
{
    m_url = normalizeUrl(url);
    if (!key.trimmed().isEmpty()) m_key = key.trimmed();
    else if (!m_pendingKey.isEmpty()) m_key = m_pendingKey;
    m_stationId = stationId.trimmed();
    m_stationName = stationName.trimmed();
    m_band = band.trimmed();
    m_freq = freq.trimmed().replace(',', '.');
    m_rst = rst.trimmed().isEmpty() ? QStringLiteral("59") : rst.trimmed();
    m_pendingUrl.clear();
    m_pendingKey.clear();

    QSettings s;
    s.setValue("wavelog_url", m_url);
    s.setValue("wavelog_key", m_key);
    s.setValue("wavelog_station_id", m_stationId);
    s.setValue("wavelog_station_name", m_stationName);
    s.setValue("wavelog_band", m_band);
    s.setValue("wavelog_freq", m_freq);
    s.setValue("wavelog_rst", m_rst);
    emit settingsChanged();
    const bool active = loggedIn();
    const QString station = m_stationName.isEmpty() ? m_stationId : m_stationName;
    setStatusTr([active, station] {
        return active ? tr("Saved – logging is active (station %1).").arg(station)
                      : tr("Saved – URL, API key or station profile still missing for logging.");
    });
}

void WavelogClient::logout()
{
    m_key.clear();
    m_stationId.clear();
    m_stationName.clear();
    m_pendingKey.clear();
    m_pendingUrl.clear();
    m_stations.clear();
    m_lastLogged.clear();
    QSettings s;
    s.remove("wavelog_key");
    s.remove("wavelog_station_id");
    s.remove("wavelog_station_name");
    emit stationsChanged();
    emit settingsChanged();
    setStatusTr([] { return tr("Logged out – API key and station profile removed."); });
}

void WavelogClient::logQso(const QString &call, const QString &mode, const QString &band,
                    const QString &freqMHz, const QString &rstSent, const QString &rstRcvd,
                    const QString &comment)
{
    doLog(call, mode, band, freqMHz, rstSent, rstRcvd, comment, false);
}

void WavelogClient::logQsoForce(const QString &call, const QString &mode, const QString &band,
                    const QString &freqMHz, const QString &rstSent, const QString &rstRcvd,
                    const QString &comment)
{
    doLog(call, mode, band, freqMHz, rstSent, rstRcvd, comment, true);
}

void WavelogClient::doLog(const QString &rawCall, const QString &mode, const QString &bandIn,
                    const QString &freqIn, const QString &rstSent, const QString &rstRcvd,
                    const QString &comment, bool force)
{
    const QString call = cleanCallsign(rawCall);
    if (!loggedIn()) { emit qsoFailed(call, tr("Wavelog is not set up (Settings → Login \\ Wavelog).")); return; }
    if (!isValidCallsign(call)) { emit qsoFailed(call, tr("\"%1\" is not a valid callsign.").arg(rawCall.trimmed())); return; }
    if (!force) {
        const int secs = secondsSinceLogged(call);
        if (secs >= 0) {
            emit qsoFailed(call, tr("%1 was already logged %2 min ago.").arg(call).arg(qMax(1, (secs + 59) / 60)));
            return;
        }
    }

    QString freq = (freqIn.trimmed().isEmpty() ? m_freq : freqIn.trimmed()).replace(',', '.');
    bool ok = false;
    const double f = freq.toDouble(&ok);
    if (!ok || f <= 0) freq.clear();
    QString band = bandIn.trimmed().isEmpty() ? m_band : bandIn.trimmed();
    if (band.isEmpty() && !freq.isEmpty()) band = bandForFreq(f);
    if (band.isEmpty()) { emit qsoFailed(call, tr("No band set – please enter a default band in the Wavelog settings.")); return; }

    const QVariantMap am = adifModeFor(mode);
    const QDateTime now = QDateTime::currentDateTimeUtc();
    const QString rs = rstSent.trimmed().isEmpty() ? m_rst : rstSent.trimmed();
    const QString rr = rstRcvd.trimmed().isEmpty() ? m_rst : rstRcvd.trimmed();

    const QString adif = buildAdif({
        {"call", call},
        {"band", band.toLower()},
        {"freq", freq},
        {"mode", am.value("mode").toString()},
        {"submode", am.value("submode").toString()},
        {"qso_date", now.toString("yyyyMMdd")},
        {"time_on", now.toString("HHmmss")},
        {"time_off", now.toString("HHmmss")},
        {"rst_sent", rs},
        {"rst_rcvd", rr},
        {"prop_mode", "INTERNET"},
        {"comment", comment.trimmed()},
    });

    QJsonObject body;
    body["key"] = m_key;
    body["station_profile_id"] = m_stationId;
    body["type"] = "adif";
    body["string"] = adif;

    QNetworkRequest req(QUrl(m_url + "api/qso"));
    req.setTransferTimeout(kTimeoutMs);
    req.setHeader(QNetworkRequest::ContentTypeHeader, "application/json");
    req.setRawHeader("Accept", "application/json");
    beginBusy();
    QNetworkReply *reply = m_nam->post(req, QJsonDocument(body).toJson(QJsonDocument::Compact));
    connect(reply, &QNetworkReply::finished, this, [this, reply, call]() {
        reply->deleteLater();
        endBusy();
        const QByteArray resp = reply->readAll();
        const QJsonObject o = QJsonDocument::fromJson(resp).object();
        if (reply->error() == QNetworkReply::NoError && o.value("status").toString() == "created"
            && o.value("adif_errors").toInt() == 0) {
            m_lastLogged.insert(call, QDateTime::currentDateTimeUtc());
            emit qsoLogged(call, tr("%1 logged to Wavelog ✓").arg(call));
            return;
        }
        if (reply->error() == QNetworkReply::NoError) {
            emit qsoFailed(call, tr("Wavelog did not accept the QSO (response: %1).")
                    .arg(o.value("status").toString().isEmpty() ? tr("unknown") : o.value("status").toString()));
            return;
        }
        emit qsoFailed(call, networkErrorText(reply, resp));
    });
}