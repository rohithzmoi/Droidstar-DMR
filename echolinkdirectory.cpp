/*
    EchoLink directory client for DroitStar (own implementation).

    This program is free software: you can redistribute it and/or modify
    it under the terms of the GNU General Public License as published by
    the Free Software Foundation, either version 3 of the License, or
    (at your option) any later version.
*/
#include "echolinkdirectory.h"
#include <QDateTime>
#include <QVariantMap>
#include <QDebug>

static const int EL_DIR_PORT = 5200;
static const int EL_DIR_TIMEOUT_MS = 30000;
static const int EL_DIR_KEEPALIVE_MS = 6 * 60 * 1000;   // renew the ONLINE message every 6 min

EchoLinkDirectory::EchoLinkDirectory(QObject *parent) : QObject(parent)
{
    m_servers << "servers.echolink.org" << "naeu.echolink.org" << "backup.echolink.org";
    m_timeout.setSingleShot(true);
    connect(&m_timeout, &QTimer::timeout, this, &EchoLinkDirectory::onTimeout);
    connect(&m_keepalive, &QTimer::timeout, this, &EchoLinkDirectory::onKeepalive);
}

EchoLinkDirectory::~EchoLinkDirectory()
{
    m_timeout.stop();
    m_keepalive.stop();
    if (m_sock) {
        m_sock->disconnect(this);
        m_sock->abort();
        delete m_sock;
        m_sock = nullptr;
    }
}

void EchoLinkDirectory::setCredentials(const QString &call, const QString &password, const QString &location)
{
    m_call = call.trimmed().toUpper();
    m_password = password;
    m_location = location.trimmed();
}

void EchoLinkDirectory::setServers(const QStringList &servers)
{
    if (!servers.isEmpty()) m_servers = servers;
}

QString EchoLinkDirectory::typeForCall(const QString &call)
{
    if (call.startsWith('*')) return QStringLiteral("conference");
    if (call.endsWith(QLatin1String("-L"))) return QStringLiteral("link");
    if (call.endsWith(QLatin1String("-R"))) return QStringLiteral("repeater");
    return QStringLiteral("user");
}

QByteArray EchoLinkDirectory::loginCommand(const char *statusPart) const
{
    // "l" CALL 0xAC 0xAC PASS CR STATUS CR LOCATION CR  (Latin-1)
    QByteArray cmd("l");
    cmd += m_call.toLatin1();
    cmd += "\xAC\xAC";
    cmd += m_password.toLatin1();
    cmd += '\r';
    cmd += statusPart;
    cmd += '\r';
    cmd += m_location.left(27).toLatin1();
    cmd += '\r';
    return cmd;
}

void EchoLinkDirectory::refresh()
{
    if (m_state != Idle) return;
    if (m_call.isEmpty() || m_password.isEmpty()) {
        finishWithError(QStringLiteral("EchoLink: callsign or password missing"));
        return;
    }
    m_serverTries = 0;
    startStep(LoggingIn);
}

void EchoLinkDirectory::goOffline()
{
    m_keepalive.stop();
    if (m_call.isEmpty() || m_password.isEmpty() || m_lastOkMs == 0) return;
    if (m_state != Idle) return;
    m_serverTries = 0;
    startStep(LoggingOff);
}

void EchoLinkDirectory::onKeepalive()
{
    // renew the ONLINE status at the server and update the list at the same time
    refresh();
}

void EchoLinkDirectory::startStep(State s)
{
    const bool wasBusy = busy();
    m_state = s;
    m_buf.clear();
    m_gotOk = false;
    if (wasBusy != busy()) emit busyChanged();
    connectCurrent();
}

void EchoLinkDirectory::connectCurrent()
{
    if (m_sock) {
        m_sock->disconnect(this);
        m_sock->abort();
        m_sock->deleteLater();
        m_sock = nullptr;
    }
    m_sock = new QTcpSocket(this);
    connect(m_sock, &QTcpSocket::connected, this, &EchoLinkDirectory::onConnected);
    connect(m_sock, &QTcpSocket::readyRead, this, &EchoLinkDirectory::onReadyRead);
    connect(m_sock, &QTcpSocket::disconnected, this, &EchoLinkDirectory::onDisconnected);
    connect(m_sock, &QAbstractSocket::errorOccurred, this, &EchoLinkDirectory::onSocketError);
    const QString host = m_servers.value(m_serverIdx % qMax(1, int(m_servers.size())));
    qDebug() << "EchoLinkDirectory: connect" << host << "state" << m_state;
    m_timeout.start(EL_DIR_TIMEOUT_MS);
    m_sock->connectToHost(host, EL_DIR_PORT);
}

void EchoLinkDirectory::onConnected()
{
    if (!m_sock) return;
    if (m_state == LoggingIn) {
        const QString t = QDateTime::currentDateTime().toString(QStringLiteral("HH:mm"));
        m_sock->write(loginCommand(QByteArray("ONLINE3.38(" + t.toLatin1() + ")").constData()));
    }
    else if (m_state == LoggingOff) {
        m_sock->write(loginCommand("OFF-V3.40"));
    }
    else if (m_state == Listing) {
        m_sock->write("s");
    }
}

void EchoLinkDirectory::onReadyRead()
{
    if (!m_sock) return;
    m_buf += m_sock->readAll();
    if (m_buf.size() > 8 * 1024 * 1024) {           // protection against endless data
        finishWithError(QStringLiteral("EchoLink: directory response too large"));
        return;
    }
    if ((m_state == LoggingIn || m_state == LoggingOff) && m_buf.startsWith("OK")) {
        m_gotOk = true;
        m_timeout.stop();
        m_sock->disconnect(this);
        m_sock->abort();
        m_sock->deleteLater();
        m_sock = nullptr;
        if (m_state == LoggingIn) {
            startStep(Listing);
        }
        else {
            m_state = Idle;
            emit busyChanged();
        }
    }
    else if (m_state == Listing && m_buf.contains("+++")) {
        m_timeout.stop();
        m_sock->disconnect(this);
        m_sock->abort();
        m_sock->deleteLater();
        m_sock = nullptr;
        const bool ok = parseList(m_buf);
        m_state = Idle;
        emit busyChanged();
        if (ok) {
            m_lastOkMs = QDateTime::currentMSecsSinceEpoch();
            m_keepalive.start(EL_DIR_KEEPALIVE_MS);
            emit stationsUpdated();
        }
    }
}

void EchoLinkDirectory::onDisconnected()
{
    if (m_state == Idle) return;
    m_timeout.stop();
    if (m_state == LoggingIn || m_state == LoggingOff) {
        if (m_buf.startsWith("OK")) return;          // already handled in onReadyRead
        if (m_buf.isEmpty()) {
            tryNextServer(QStringLiteral("connection closed"));
            return;
        }
        if (m_state == LoggingOff) { m_state = Idle; emit busyChanged(); return; }
        // Reply other than OK: fetch the list anyway, the server reports the error there (e.g. wrong password)
        qDebug() << "EchoLinkDirectory: login reply" << m_buf.left(64);
        startStep(Listing);
        return;
    }
    if (m_state == Listing) {
        if (m_buf.isEmpty()) {
            tryNextServer(QStringLiteral("empty station list"));
            return;
        }
        const bool ok = parseList(m_buf);
        m_state = Idle;
        emit busyChanged();
        if (ok) {
            m_lastOkMs = QDateTime::currentMSecsSinceEpoch();
            m_keepalive.start(EL_DIR_KEEPALIVE_MS);
            emit stationsUpdated();
        }
    }
}

void EchoLinkDirectory::onSocketError(QAbstractSocket::SocketError e)
{
    if (e == QAbstractSocket::RemoteHostClosedError) return;   // normal end -> onDisconnected
    if (m_state == Idle || !m_sock) return;
    tryNextServer(m_sock->errorString());
}

void EchoLinkDirectory::onTimeout()
{
    if (m_state == Idle) return;
    tryNextServer(QStringLiteral("timeout"));
}

void EchoLinkDirectory::tryNextServer(const QString &why)
{
    qDebug() << "EchoLinkDirectory: server" << m_servers.value(m_serverIdx % qMax(1, int(m_servers.size()))) << "failed:" << why;
    m_timeout.stop();
    m_serverIdx = (m_serverIdx + 1) % qMax(1, int(m_servers.size()));
    if (++m_serverTries >= m_servers.size()) {
        if (m_state == LoggingOff) {
            m_state = Idle;
            emit busyChanged();
            return;
        }
        finishWithError(QStringLiteral("EchoLink directory not reachable (") + why + QStringLiteral(")"));
        return;
    }
    const State s = m_state;
    startStep(s == Listing ? LoggingIn : s);
}

void EchoLinkDirectory::finishWithError(const QString &msg)
{
    m_timeout.stop();
    if (m_sock) {
        m_sock->disconnect(this);
        m_sock->abort();
        m_sock->deleteLater();
        m_sock = nullptr;
    }
    const bool wasBusy = busy();
    m_state = Idle;
    m_lastError = msg;
    if (wasBusy) emit busyChanged();
    emit error(msg);
}

bool EchoLinkDirectory::parseList(const QByteArray &data)
{
    // "@@@\n" COUNT "\n" { CALL "\n" DATA "\n" ID "\n" IP "\n" } "+++"
    int pos = data.indexOf("@@@\n");
    if (pos < 0) {
        finishWithError(QStringLiteral("EchoLink: invalid directory response"));
        return false;
    }
    pos += 4;
    auto nextLine = [&](QByteArray &out) -> bool {
        const int nl = data.indexOf('\n', pos);
        if (nl < 0) return false;
        out = data.mid(pos, nl - pos);
        if (out.endsWith('\r')) out.chop(1);
        pos = nl + 1;
        return true;
    };

    QByteArray line;
    if (!nextLine(line)) {
        finishWithError(QStringLiteral("EchoLink: truncated directory response"));
        return false;
    }
    int count = line.trimmed().toInt();
    QVector<Station> list;
    list.reserve(qMax(0, count));
    m_message.clear();

    while (count-- > 0) {
        QByteArray c, d, id, ip;
        if (!nextLine(c) || !nextLine(d) || !nextLine(id) || !nextLine(ip)) break;
        const QString call = QString::fromLatin1(c);
        const QString dat = QString::fromLatin1(d);
        if (call == QLatin1String(".")) { ++count; continue; }   // placeholder does not count
        if (call == QLatin1String(" ")) {                    // server message
            m_message += dat.trimmed() + '\n';
            continue;
        }
        Station s;
        s.call = call.trimmed();
        s.type = typeForCall(s.call);
        s.nodeId = id.trimmed().toInt();
        s.ip = QString::fromLatin1(ip).trimmed();
        // description + "[STATUS hh:mm]" at the end
        const int br = dat.lastIndexOf('[');
        if (br >= 0) {
            s.description = dat.left(br).trimmed();
            QString st = dat.mid(br + 1);
            st.remove(']');
            const QStringList parts = st.split(' ', Qt::SkipEmptyParts);
            s.status = parts.value(0).toUpper();
            s.time = parts.value(1);
        }
        else {
            s.description = dat.trimmed();
        }
        list.append(s);
    }

    if (m_message.startsWith(QLatin1String("INCORRECT PASSWORD"))) {
        finishWithError(QStringLiteral("EchoLink: ") + m_message.trimmed());
        return false;
    }
    m_stations = list;
    m_lastError.clear();
    qDebug() << "EchoLinkDirectory: stations" << m_stations.size();
    return true;
}

QVariantList EchoLinkDirectory::stationsAsVariantList() const
{
    QVariantList out;
    out.reserve(m_stations.size());
    for (const Station &s : m_stations) {
        QVariantMap m;
        m["call"] = s.call;
        m["type"] = s.type;
        m["description"] = s.description;
        m["status"] = s.status;
        m["time"] = s.time;
        m["node"] = s.nodeId;
        m["ip"] = s.ip;
        out.append(m);
    }
    return out;
}

const EchoLinkDirectory::Station *EchoLinkDirectory::findStation(const QString &callOrNode) const
{
    const QString key = callOrNode.trimmed();
    bool isNum = false;
    const int node = key.toInt(&isNum);
    for (const Station &s : m_stations) {
        if (isNum ? (s.nodeId == node) : (s.call.compare(key, Qt::CaseInsensitive) == 0))
            return &s;
    }
    return nullptr;
}
