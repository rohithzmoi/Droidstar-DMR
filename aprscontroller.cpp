#include "aprscontroller.h"
#include <QCoreApplication>
#include "aprsformat.h"
#include "aprsgeo.h"
#include "aprssymbols.h"
#include <QDateTime>
#include <QSettings>
#include <QDebug>
#include <cmath>
#include "aprssymbols.h"

AprsController::AprsController(QObject *parent)
    : QObject(parent)
{
    // Load saved settings
    const QSettings s;
    m_beaconIntervalAuto = s.value("APRS/BEACONINTERVALAUTO", true).toBool();
    m_beaconIntervalSec  = qBound(60, s.value("APRS/BEACONINTERVAL", 900).toInt(), 86400);

    // NEW: motion beaconing
    m_beaconMoveIntervalSec = qBound(1, s.value("APRS/BEACONINTERVALMOVE", 20).toInt(), 3600);
    m_beaconMoveDistM       = qBound(10, s.value("APRS/BEACONMOVEDIST", 50).toInt(), 5000);

    m_beaconComment      = s.value("APRS/BEACONCOMMENT").toString();
    m_qrtText            = s.value("APRS/QRTTEXT", "QRT - DroidStar, 73").toString();
    m_useGps             = s.value("APRS/USEGPS", false).toBool();
    loadSymbolPrefs();
    const QString sym = s.value("APRS/SYMBOL").toString();
    if (sym.size() >= 2) applySymbol(sym);

    m_tickTimer.setInterval(1000);
    connect(&m_tickTimer, &QTimer::timeout, this, [this]() {
        if (!m_running) return;
        if (QDateTime::currentMSecsSinceEpoch() - m_lastBeaconMs
            >= qint64(effectiveIntervalSec()) * 1000) {
            beaconNow();
            qDebug() << "[APRS] beaconNow using comment:" << m_beaconComment;
        }
    });

    m_retryTimer.setInterval(12 * 1000);
    connect(&m_retryTimer, &QTimer::timeout, this, [this]() {
        if (!m_client.isConnected() || !m_client.isVerified()) return;
        bool changed = false;
        for (int i = m_pending.size() - 1; i >= 0; --i) {
            QVariantMap m = m_pending.at(i);
            if (m.value("attempts").toInt() >= 6) {          // given up
                m_pending.removeAt(i);
                const QString peer = m.value("peer").toString();
                const QString no = m.value("msgNo").toString();
                for (int j = m_messages.size() - 1; j >= 0; --j) {
                    QVariantMap mm = m_messages.at(j).toMap();
                    if (!mm.value("incoming").toBool()
                        && mm.value("peer").toString() == peer
                        && mm.value("msgNo").toString() == no) {
                        mm.insert("failed", true);
                        m_messages[j] = mm;
                        break;
                    }
                }
                changed = true;
                continue;
            }
            m.insert("attempts", m.value("attempts").toInt() + 1);
            m_client.sendMessage(m.value("peer").toString(), m.value("text").toString(),
                                 m.value("msgNo").toString());
            m_pending[i] = m;
        }
        if (changed) emit messagesChanged();
    });

    connect(&m_client, &AprsIsClient::connectedTo, this, [this](const QString &host) {
        m_connState = 1;
        emit stateChanged();
        // as in the original: re-send the pending beacon and unacknowledged messages (3 h)
        if (m_beaconPending) { m_beaconPending = false; beaconNow(); }
        const qint64 now = QDateTime::currentMSecsSinceEpoch();
        for (int i = 0; i < m_pending.size(); ++i) {
            QVariantMap m = m_pending.at(i);
            if (now - m.value("atMs").toLongLong() < qint64(3) * 3600 * 1000) {
                m.insert("attempts", m.value("attempts").toInt() + 1);
                m_client.sendMessage(m.value("peer").toString(), m.value("text").toString(),
                                     m.value("msgNo").toString());
                m_pending[i] = m;
            }
        }
        emit logMessage(QString("APRS-IS connected: %1").arg(host));
    });
    connect(&m_client, &AprsIsClient::disconnected, this, [this]() {
        m_connState = 0;                 // client re-connects on its own, status "reconnecting"
        emit stateChanged();
    });
    connect(&m_client, &AprsIsClient::logMessage, this, &AprsController::logMessage);
    connect(&m_client, &AprsIsClient::lineReceived, this, &AprsController::handleLine);

    connect(&m_client, &AprsIsClient::verifiedChanged, this, [this](bool v) {
        m_connState = v ? 2 : 1;
        emit stateChanged();
    });
}

QString AprsController::statusText() const
{
    switch (m_connState) {
    case 2:  return tr("connected (verified)");
    case 1:  return tr("connected (not verified)");
    case 0:  return tr("disconnected — reconnecting");
    default: return tr("off");
    }
}

void AprsController::setGpsStatus(const char *source, const QString &a1, const QString &a2)
{
    // Keep the untranslated source so gpsStatus() can be re-translated after a language switch.
    m_gpsStatusSource = QString::fromUtf8(source);
    m_gpsStatusArg1 = a1;
    m_gpsStatusArg2 = a2;
}

QString AprsController::gpsStatus() const
{
    if (m_gpsStatusSource.isEmpty())
        return QString();
    QString s = QCoreApplication::translate("AprsController", m_gpsStatusSource.toUtf8().constData());
    if (s.contains(QLatin1String("%2")))
        return s.arg(m_gpsStatusArg1, m_gpsStatusArg2);
    if (s.contains(QLatin1String("%1")))
        return s.arg(m_gpsStatusArg1);
    return s;
}

QString AprsController::filterString() const
{
    // r/<lat %.2f>/<lon %.2f>/<km>, radius clamped to 1..500 (as in AprsSession);
    // empty without own position -> client default r/0/0/1
    if (!AprsGeo::hasPosition(m_lat, m_lon))
        return QString();
    return QString("r/%1/%2/%3")
        .arg(m_lat, 0, 'f', 2)
        .arg(m_lon, 0, 'f', 2)
        .arg(qBound(1, m_rangeKm, 500));
}

void AprsController::setBeaconMoveIntervalSec(int sec)
{
    const int t = qBound(1, sec, 3600);
    if (m_beaconMoveIntervalSec == t) return;
    m_beaconMoveIntervalSec = t;
    { QSettings s; s.setValue("APRS/BEACONINTERVALMOVE", t); s.sync(); }
    qDebug() << "[APRS] setBeaconMoveIntervalSec:" << t;
    emit stateChanged();
}

void AprsController::setBeaconMoveDistM(int m)
{
    const int t = qBound(10, m, 5000);
    if (m_beaconMoveDistM == t) return;
    m_beaconMoveDistM = t;
    { QSettings s; s.setValue("APRS/BEACONMOVEDIST", t); s.sync(); }
    qDebug() << "[APRS] setBeaconMoveDistM:" << t;
    emit stateChanged();
}

void AprsController::start(double lat, double lon, const QString &call, int rangeKm, int aprsSsid, const QString &manualPass)
{
    Q_UNUSED(aprsSsid);   // SSID now comes from the beacon symbol

    m_baseCall = call.toUpper().trimmed();
    const int dash = m_baseCall.indexOf('-');
    if (dash >= 0) m_baseCall = m_baseCall.left(dash);   // base call as in the original
    if (m_baseCall.isEmpty()) {
        emit logMessage("APRS: no callsign set");
        return;
    }

    // Apply the symbol in advance: sets the table/code characters and derives
    // the device type (SSID) from them — the beacon symbol is the only selection.
    applySymbol(m_aprsSymbol);

    // SSID from the beacon symbol: car '>' -> 9, bicycle 'b' -> 7, otherwise none.
    qDebug() << "[APRS] SSID from beacon symbol:" << m_ssidFromSymbol;
    const int effectiveSsid = m_ssidFromSymbol;

    m_loginCall = effectiveSsid > 0
                      ? m_baseCall + "-" + QString::number(effectiveSsid)
                      : m_baseCall;
    m_lat = lat;
    m_lon = lon;
    m_rangeKm = qBound(1, rangeKm, 500);

    // ── GPS tracking: start the source when GPS is enabled, the GPS position takes precedence ──
    if (m_useGps) {
        ensureGpsSource();
        if (m_gpsSource) m_gpsSource->startUpdates();
        if (gpsUsable()) {
            m_lat = m_gpsLat;
            m_lon = m_gpsLon;
            qDebug() << "[APRS] starting with GPS position:" << m_lat << m_lon;
        } else {
            qDebug() << "[APRS] GPS enabled, but no usable fix yet — starting with the passed position";
        }
    }

    const QString pass = manualPass.trimmed();
    const QString passcode = pass.isEmpty()
                                 ? AprsIsClient::passcode(m_baseCall)  // automatic as before
                                 : pass;                    // manual overrides
    m_client.setCredentials({ "aprs2.thueringen.link", "rotate.aprs2.net", "euro.aprs2.net" },
                            14580, m_loginCall, passcode, filterString());
    m_client.start();

    m_running = true;
    m_beaconPending = true;    // first beacon on connect
    m_connState = 0;
    m_tickTimer.start();
    m_retryTimer.start();
    emit stateChanged();
}

void AprsController::setRouteActive(bool on)
{
    if (on && !m_running) {
        qDebug() << "[APRS] Route not possible: APRS is not running";
        return;
    }
    if (m_routeActive == on)
        return;
    m_routeActive = on;
    m_useGps = on;
    if (on) {
        startGps();
        m_movedSinceBeacon = true;   // send the first beacon right away
    } else {
        stopGps();
    }
    qDebug() << "[APRS] Route" << (on ? "on" : "off");
    emit routeActiveChanged();
    emit gpsChanged();
}

void AprsController::stop()
{
    m_tickTimer.stop();
    m_retryTimer.stop();
    m_client.stop();
    if (m_routeActive) {
        m_routeActive = false;
        emit routeActiveChanged();
    }
    m_useGps = false;
    stopGps();
    m_running = false;
    m_connState = -1;
    m_beaconPending = false;
    emit stateChanged();
}

void AprsController::updatePosition(double lat, double lon)
{
    if (m_routeActive) return;   // the GPS position has priority
    m_lat = lat;
    m_lon = lon;
    if (m_running)
        m_client.setFilter(filterString());
}

void AprsController::setRangeKm(int km)
{
    m_rangeKm = qBound(1, km, 500);
    if (m_running)
        m_client.setFilter(filterString());
}

void AprsController::beaconNow()
{
    if (!m_running) return;

    qDebug() << "[APRS] GPS fix:" << m_gpsLat << m_gpsLon;
    if (m_routeActive) {
        m_lat = m_gpsLat;
        m_lon = m_gpsLon;
        if (m_running) m_client.setFilter(filterString());
        if (AprsGeo::hasPosition(m_lastBeaconLat, m_lastBeaconLon)
            && distanceMeters(m_lastBeaconLat, m_lastBeaconLon, m_gpsLat, m_gpsLon)
                   >= double(m_beaconMoveDistM))
            m_movedSinceBeacon = true;
    }

    if (!AprsGeo::hasPosition(m_lat, m_lon)) {
        emit logMessage("Beacon dropped: no own position");
        return;
    }

    if (!m_client.isConnected() || !m_client.isVerified()) {
        m_beaconPending = true;
        return;
    }

    QString body = AprsFormat::positionBody(m_lat, m_lon, m_symTable, m_symCode);
    if (!m_beaconComment.isEmpty())
        body += " " + m_beaconComment;

    qDebug() << "[APRS] beacon sent:" << body;
    m_client.sendBeacon(body);

    m_lastBeaconMs = QDateTime::currentMSecsSinceEpoch();
    m_lastBeaconLat = m_lat;
    m_lastBeaconLon = m_lon;
    m_movedSinceBeacon = false;
    m_beaconPending = false;
}

void AprsController::sendQrt()
{
    m_client.sendBeacon(AprsFormat::statusBody(m_qrtText));
}

void AprsController::sendMessage(const QString &to, const QString &text)
{
    const QString peer = to.toUpper().trimmed();
    if (peer.isEmpty() || text.trimmed().isEmpty()) return;
    const QString msgNo = QString::number((++m_msgCounter % 999) + 1);   // 1..999
    QVariantMap m;
    m.insert("peer", peer);
    m.insert("text", text.trimmed());
    m.insert("msgNo", msgNo);
    m.insert("attempts", 1);
    m.insert("atMs", QDateTime::currentMSecsSinceEpoch());
    m_pending.append(m);
    m_client.sendMessage(peer, text.trimmed(), msgNo);
    appendMessage(peer, text.trimmed(), false, msgNo);
}

void AprsController::clearMessages()
{
    m_messages.clear();
    m_pending.clear();
    emit messagesChanged();
}

void AprsController::handleLine(const QString &line)
{
    const AprsPacket p = AprsParser::parse(line);
    if (p.type == AprsPacket::Position)      handlePosition(p);
    else if (p.type == AprsPacket::Message)  handleMessage(p);
}

void AprsController::handlePosition(const AprsPacket &p)
{
    m_store.upsert(p, QDateTime::currentMSecsSinceEpoch());
    refreshStations();
}

void AprsController::handleMessage(const AprsPacket &p)
{
    // as in the original: only accept messages addressed to our own callsign
    const QString to = p.to.toUpper();
    if (to != m_loginCall && to != m_baseCall) return;

    if (p.isAck)    { markAcked(p.call, p.msgNo); return; }
    if (p.isReject) { return; }                    // reject is ignored

    appendMessage(p.call, p.text, true, p.msgNo);
    if (!p.msgNo.isEmpty())
        m_client.sendAck(p.call, p.msgNo);               // acknowledge receipt
}

void AprsController::markAcked(const QString &peer, const QString &msgNo)
{
    bool changed = false;
    for (int i = m_pending.size() - 1; i >= 0; --i) {
        const QVariantMap m = m_pending.at(i);
        if (m.value("peer").toString() == peer && m.value("msgNo").toString() == msgNo) {
            m_pending.removeAt(i);
            changed = true;
        }
    }
    for (int j = 0; j < m_messages.size(); ++j) {
        QVariantMap mm = m_messages.at(j).toMap();
        if (!mm.value("incoming").toBool()
            && mm.value("peer").toString() == peer
            && mm.value("msgNo").toString() == msgNo) {
            mm.insert("acked", true);
            m_messages[j] = mm;
            changed = true;
        }
    }
    if (changed) emit messagesChanged();
}

void AprsController::appendMessage(const QString &peer, const QString &text, bool incoming,
                                   const QString &msgNo)
{
    QVariantMap m;
    m.insert("peer", peer);
    m.insert("text", text);
    m.insert("incoming", incoming);
    m.insert("msgNo", msgNo);
    m.insert("acked", false);
    m.insert("failed", false);
    m.insert("at", QDateTime::currentDateTime().toString("HH:mm:ss"));
    m_messages.append(m);
    while (m_messages.size() > 500)
        m_messages.removeFirst();
    emit messagesChanged();
}

void AprsController::refreshStations()
{
    m_store.prune(QDateTime::currentMSecsSinceEpoch());  // max. station age 1 h
    const QList<AprsNear> near = m_store.nearby(m_lat, m_lon);
    QVariantList list;
    for (const AprsNear &n : near) {
        QVariantMap m;
        m.insert("call", n.station.call);
        m.insert("comment", n.station.cleanComment);
        m.insert("sym", QString(n.station.symTable) + n.station.symCode);
        m.insert("distKm", n.distKm);
        m.insert("bearing", qRound(n.bearingDeg));
        m.insert("compass", AprsGeo::compass(n.bearingDeg));
        m.insert("locator", AprsGeo::latLonToLocator(n.station.lat, n.station.lon));
        QStringList wxRows;                    // short text as in AprsWeather.short()
        if (n.station.wx.valid) {
            if (n.station.wx.tempC > -999.0)   wxRows << QString("Temp %1 °C").arg(n.station.wx.tempC, 0, 'f', 1);
            if (n.station.wx.windKmh >= 0.0)   wxRows << QString("Wind %1 km/h").arg(n.station.wx.windKmh, 0, 'f', 0);
            if (n.station.wx.humidityPct >= 0) wxRows << QString("RH %1 %").arg(n.station.wx.humidityPct);
            if (n.station.wx.pressureHpa > 0.0) wxRows << QString("%1 hPa").arg(n.station.wx.pressureHpa, 0, 'f', 1);
        }
        m.insert("wx", wxRows.join(" · "));
        m.insert("lastHeard", QDateTime::fromMSecsSinceEpoch(n.station.lastHeard).toString("HH:mm"));
        list.append(m);
    }
    m_stations = list;
    emit stationsChanged();
}

// ──── Beacon interval: manual or automatic like aprs.fi ────
// aprs.fi principle: at least 20 s (while moving), at most 5 min (stationary)

void AprsController::setBeaconIntervalSec(int sec)
{
    m_beaconIntervalSec = qBound(60, sec, 86400);
    if (!m_beaconIntervalAuto) {               // only a manually chosen value is persisted
        QSettings s;
        s.setValue("APRS/BEACONINTERVAL", m_beaconIntervalSec);
        s.sync();
    }
    emit stateChanged();
}

bool AprsController::beaconIntervalAuto() const
{
    return m_beaconIntervalAuto;
}

void AprsController::setBeaconIntervalAuto(bool on)
{
    if (m_beaconIntervalAuto == on) return;
    m_beaconIntervalAuto = on;
    QSettings s;
    s.setValue("APRS/BEACONINTERVALAUTO", on);
    if (!on) s.setValue("APRS/BEACONINTERVAL", m_beaconIntervalSec);
    s.sync();
    emit beaconIntervalAutoChanged();
    emit stateChanged();
}

int AprsController::effectiveIntervalSec() const
{
    if (!m_beaconIntervalAuto)
        return m_beaconIntervalSec;          // manually chosen
    // As in the aprs.fi app: short interval while moving, otherwise max. 5 min
    if (m_routeActive && gpsUsable() && m_movedSinceBeacon)
        return m_beaconMoveIntervalSec;
    return 300;                    // stationary: max. 5 min (aprs.fi principle)
}

double AprsController::distanceMeters(double lat1, double lon1, double lat2, double lon2)
{
    const double rad = 3.14159265358979323846 / 180.0;
    const double dLat = (lat2 - lat1) * rad;
    const double dLon = (lon2 - lon1) * rad;
    const double a = std::sin(dLat / 2) * std::sin(dLat / 2)
                     + std::cos(lat1 * rad) * std::cos(lat2 * rad)
                           * std::sin(dLon / 2) * std::sin(dLon / 2);
    return 2.0 * 6371000.0 * std::atan2(std::sqrt(a), std::sqrt(1.0 - a));
}

// ──── Beacon symbol: one selection, from which the device type (SSID) also follows ────

QString AprsController::aprsSymbol() const
{
    return m_aprsSymbol;
}

void AprsController::setAprsSymbol(const QString &v)
{
    if (m_aprsSymbol == v) return;
    applySymbol(v);
    QSettings s;
    s.setValue("APRS/SYMBOL", v);
    s.sync();
}

void AprsController::applySymbol(const QString &twoChars)
{
    if (twoChars.size() >= 2) {
        m_symTable = twoChars.at(0);
        m_symCode  = twoChars.at(1);
    }
    m_aprsSymbol = twoChars;

    // Device type (SSID) follows the symbol: car -> 9, bicycle -> 7, otherwise without SSID.
    // Takes effect at the next APRS start (login callsign).
    m_ssidFromSymbol = (m_symCode == '>') ? 9
                       : (m_symCode == 'b') ? 7 : 0;

    emit aprsSymbolChanged();
    emit stateChanged();
}

QString AprsController::defaultSymbolForSsid(int ssid)
{
    switch (ssid) {
    case 7:  return "/b";     // bicycle
    case 9:  return "/>";     // car
    default: return "/-";     // house (QTH)
    }
}

// ──── Symbol catalog: order and activation ────

// ──── Symbol catalog: order and activation ────
void AprsController::loadSymbolPrefs()
{
    QStringList defaults;
    for (const auto &e : AprsSymbols::all())
        defaults.append(AprsSymbols::keyOf(e));

    QSettings s;
    m_symbolOrder = s.value("APRS/SYMBOLORDER", defaults).toStringList();
    for (const QString &k : defaults)
        if (!m_symbolOrder.contains(k)) m_symbolOrder.append(k);   // append new entries
    for (int i = m_symbolOrder.size() - 1; i >= 0; --i)
        if (!defaults.contains(m_symbolOrder.at(i)))
            m_symbolOrder.removeAt(i);                    // remove unknown ones

    m_symbolsOff = s.value("APRS/SYMBOLOFF", QStringList()).toStringList();
}

void AprsController::saveSymbolPrefs()
{
    QSettings s;
    s.setValue("APRS/SYMBOLORDER", m_symbolOrder);
    s.setValue("APRS/SYMBOLOFF", m_symbolsOff);
    s.sync();
}

QVariantList AprsController::symbolCatalog() const
{
    QVariantList out;
    const int n = m_symbolOrder.size();
    for (int i = 0; i < n; ++i) {
        const QString key = m_symbolOrder.at(i);
        QVariantMap m;
        m.insert("key", key);
        m.insert("index", i);
        m.insert("last", i == n - 1);
        m.insert("enabled", !m_symbolsOff.contains(key));
        for (const auto &e : AprsSymbols::all()) {
            if (AprsSymbols::keyOf(e) == key) {
                m.insert("label", AprsSymbols::labelOf(e));
                break;
            }
        }
        out.append(m);
    }
    return out;
}

QVariantList AprsController::symbolList() const
{
    QVariantList out;
    for (const QString &key : m_symbolOrder) {
        if (m_symbolsOff.contains(key)) continue;
        for (const auto &e : AprsSymbols::all()) {
            if (AprsSymbols::keyOf(e) == key) {
                QVariantMap m;
                m.insert("key", key);
                m.insert("label", AprsSymbols::labelOf(e));
                out.append(m);
                break;
            }
        }
    }
    return out;
}

void AprsController::symbolMove(const QString &key, int delta)
{
    const int i = m_symbolOrder.indexOf(key);
    if (i < 0) return;
    const int j = qBound(0, i + delta, m_symbolOrder.size() - 1);
    if (i == j) return;
    m_symbolOrder.move(i, j);
    saveSymbolPrefs();
    emit symbolsChanged();
}

void AprsController::symbolSetEnabled(const QString &key, bool on)
{
    if (on) {
        if (!m_symbolsOff.removeOne(key)) return;
    } else {
        if (m_symbolsOff.contains(key)) return;
        m_symbolsOff.append(key);
    }
    saveSymbolPrefs();
    emit symbolsChanged();
}

void AprsController::symbolSetAllEnabled(bool on)
{
    if (on && !m_symbolsOff.isEmpty())
        m_symbolsOff.clear();
    else if (!on && m_symbolsOff.size() != m_symbolOrder.size())
        m_symbolsOff = m_symbolOrder;
    else
        return;
    saveSymbolPrefs();
    emit symbolsChanged();
}

void AprsController::symbolReset()
{
    QStringList defaults;
    for (const auto &e : AprsSymbols::all())
        defaults.append(AprsSymbols::keyOf(e));
    m_symbolOrder = defaults;
    m_symbolsOff.clear();
    saveSymbolPrefs();
    emit symbolsChanged();
}

// ──── Beacon text / QRT text ────

QString AprsController::beaconComment() const
{
    return m_beaconComment;
}

void AprsController::setBeaconComment(const QString &v)
{
    const QString t = v.left(60);
    qDebug() << "[APRS] setBeaconComment old:" << m_beaconComment << "new:" << t;
    if (m_beaconComment == t) return;
    m_beaconComment = t;
    { QSettings s; s.setValue("APRS/BEACONCOMMENT", t); s.sync(); }
    qDebug() << "[APRS] beaconComment set:" << t;
    emit beaconCommentChanged();
}

QString AprsController::qrtText() const
{
    return m_qrtText;
}

void AprsController::setQrtText(const QString &v)
{
    if (m_qrtText == v) return;
    m_qrtText = v;
    QSettings s;
    s.setValue("APRS/QRTTEXT", v);
    s.sync();
    emit qrtTextChanged();
}

// ──── GPS tracking ────

void AprsController::startGps()
{
    ensureGpsSource();
    if (m_gpsSource) {
        setGpsStatus(QT_TR_NOOP("GPS starting"));
        m_gpsSource->startUpdates();
    }
    emit gpsChanged();
}

void AprsController::setAprsUseGps(bool on)
{
    if (m_useGps == on) return;
    m_useGps = on;
    QSettings s;
    s.setValue("APRS/USEGPS", on);
    s.sync();
    if (on) {
        ensureGpsSource();
        if (m_gpsSource) m_gpsSource->startUpdates();
    } else {
        stopGps();
    }
    emit aprsUseGpsChanged();
    emit gpsChanged();
}

void AprsController::ensureGpsSource()
{
    if (m_gpsSource) return;
    m_gpsSource = QGeoPositionInfoSource::createDefaultSource(this);
    if (!m_gpsSource) {
        setGpsStatus(QT_TR_NOOP("no position source"));
        emit gpsChanged();
        return;
    }
    m_gpsSource->setPreferredPositioningMethods(QGeoPositionInfoSource::AllPositioningMethods);
    m_gpsSource->setUpdateInterval(5 * 1000);         // 5 s
    connect(m_gpsSource, &QGeoPositionInfoSource::positionUpdated,
            this, &AprsController::onPositionUpdated);
    connect(m_gpsSource, &QGeoPositionInfoSource::errorOccurred, this,
            [this](QGeoPositionInfoSource::Error e) {
                setGpsStatus(QT_TR_NOOP("GPS error %1"), QString::number(int(e)));
                qDebug() << "[APRS] GPS error:" << int(e);
                emit gpsChanged();
            });
}

void AprsController::stopGps()
{
    if (m_gpsSource) m_gpsSource->stopUpdates();
    m_gpsFix = false;
    setGpsStatus(QT_TR_NOOP("GPS off"));
    emit gpsChanged();
}

bool AprsController::gpsUsable() const
{
    if (!m_gpsFix) return false;
    // a fix older than 10 minutes is considered invalid
    return QDateTime::currentMSecsSinceEpoch() - m_gpsFixMs <= qint64(10) * 60 * 1000;
}

void AprsController::onPositionUpdated(const QGeoPositionInfo &info)
{
    if (!info.isValid()) return;
    const QGeoCoordinate c = info.coordinate();
    if (!c.isValid()) return;

    m_gpsLat = c.latitude();
    m_gpsLon = c.longitude();
    m_gpsFixMs = QDateTime::currentMSecsSinceEpoch();
    m_gpsFix = true;
    setGpsStatus(QT_TR_NOOP("Fix %1 / %2"),
                 QString::number(m_gpsLat, 'f', 5), QString::number(m_gpsLon, 'f', 5));

    if (m_useGps) {
        m_lat = m_gpsLat;
        m_lon = m_gpsLon;
        if (m_running) m_client.setFilter(filterString());

        // Movement since the last beacon? (> 50 m)
        if (AprsGeo::hasPosition(m_lastBeaconLat, m_lastBeaconLon)
            && distanceMeters(m_lastBeaconLat, m_lastBeaconLon, m_gpsLat, m_gpsLon)
                   >= double(m_beaconMoveDistM))
            m_movedSinceBeacon = true;
    }
    emit gpsChanged();
}