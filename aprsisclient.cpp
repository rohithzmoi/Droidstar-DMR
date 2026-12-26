#include "aprsisclient.h"

AprsIsClient::AprsIsClient(QObject *parent)
    : QObject(parent)
    , m_socket(new QTcpSocket(this))
{
    m_reconnectTimer.setSingleShot(true);
    m_reconnectTimer.setInterval(3000);              // 3 s reconnect as in the original
    connect(&m_reconnectTimer, &QTimer::timeout, this, [this]() { connectCurrent(); });

    connect(m_socket, &QTcpSocket::connected, this, &AprsIsClient::onConnected);
    connect(m_socket, &QTcpSocket::readyRead, this, &AprsIsClient::onReadyRead);
    connect(m_socket, &QTcpSocket::disconnected, this, &AprsIsClient::onDisconnected);
    connect(m_socket, &QAbstractSocket::errorOccurred, this, &AprsIsClient::onError);
}

void AprsIsClient::setCredentials(const QStringList &hosts, quint16 port, const QString &loginCall,
                                  const QString &passcode, const QString &filter)
{
    m_hosts = hosts;
    m_port = port;
    m_loginCall = loginCall;
    m_passcode = passcode;
    m_filter = filter;
}

void AprsIsClient::start()
{
    m_userStop = false;
    m_hostIdx = 0;
    connectCurrent();
}

void AprsIsClient::stop()
{
    m_userStop = true;
    m_reconnectTimer.stop();
    m_socket->abort();
}

void AprsIsClient::connectCurrent()
{
    if (m_userStop || m_hosts.isEmpty()) return;
    m_socket->abort();
    emit logMessage(QString("APRS-IS: connecting to %1:%2").arg(m_hosts.at(m_hostIdx)).arg(m_port));
    m_socket->connectToHost(m_hosts.at(m_hostIdx), m_port);
}

void AprsIsClient::onConnected()
{
    m_reconnectTimer.stop();
    m_connected = true;
    if (m_verified) {
        m_verified = false;
        emit verifiedChanged(false);   // a reconnection reports logged-out
    }

    // Login line as in the original, optionally with the filter in the same string
    QString login = QString("user %1 pass %2 vers DroidStar 1.0").arg(m_loginCall, m_passcode);
    if (!m_filter.isEmpty())
        login += " filter " + m_filter;
    sendLine(login);
    emit connectedTo(m_hosts.at(m_hostIdx));
}

void AprsIsClient::onReadyRead()
{
    while (m_socket->canReadLine()) {
        const QString line = QString::fromLatin1(m_socket->readLine()).trimmed();
        if (line.isEmpty()) continue;
        if (line.startsWith('#')) {
            if (line.contains("logresp")) {
                if (line.contains("verified") && !line.contains("unverified")) {
                    m_verified = true;
                    emit verifiedChanged(true);                    // NEW
                    emit logMessage(QString("APRS login verified (%1)").arg(m_hosts.at(m_hostIdx)));
                } else {
                    m_verified = false;
                    emit verifiedChanged(false);                   // NEW
                    emit logMessage("APRS NOT verified — transmissions will be dropped");
                }
            }
            continue;                    // banners/server commands are not packets
        }
        emit lineReceived(line);
    }
}

void AprsIsClient::onError(QAbstractSocket::SocketError error)
{
    if (error == QAbstractSocket::RemoteHostClosedError)
        return;                    // handled via onDisconnected
    emit logMessage(QString("APRS-IS error: %1").arg(m_socket->errorString()));
    scheduleReconnect(true);                    // connection error -> next host
}

void AprsIsClient::onDisconnected()
{
    if (m_connected)
        emit disconnected();
    m_connected = false;
    scheduleReconnect(false);                    // clean EOF -> same host
}

void AprsIsClient::scheduleReconnect(bool rotateHost)
{
    if (m_userStop || m_hosts.isEmpty()) return;
    const auto st = m_socket->state();
    if (st == QAbstractSocket::ConnectedState || st == QAbstractSocket::ConnectingState)
        return;
    if (rotateHost)
        m_hostIdx = (m_hostIdx + 1) % m_hosts.size();
    m_reconnectTimer.start();
}

void AprsIsClient::sendLine(const QString &line)
{
    if (m_socket->state() != QAbstractSocket::ConnectedState) return;
    m_socket->write((line + "\r\n").toLatin1());     // US-ASCII + CRLF as in the original
    m_socket->flush();
}

void AprsIsClient::sendRaw(const QString &raw)
{
    if (!m_verified) {                    // as in the original: canSend()
        emit logMessage("Transmission dropped (not verified)");
        return;
    }
    sendLine(raw);
}

void AprsIsClient::sendBeacon(const QString &body)
{
    sendRaw(m_loginCall + ">APRS,TCPIP*:" + body);
}

void AprsIsClient::sendMessage(const QString &to, const QString &text, const QString &msgNo)
{
    sendRaw(':' + to.toUpper().leftJustified(9, ' ') + ':' + text + '{' + msgNo);
}

void AprsIsClient::sendAck(const QString &to, const QString &msgNo)
{
    sendRaw(':' + to.toUpper().leftJustified(9, ' ') + ":ack" + msgNo);
}

void AprsIsClient::setFilter(const QString &filter)
{
    m_filter = filter;
    if (isConnected())
        sendLine("#filter " + filter);               // send live as in the original
}

QString AprsIsClient::passcode(const QString &callSign)
{
    QString call = callSign.toUpper().trimmed();
    const int dash = call.indexOf('-');
    if (dash >= 0)
        call = call.left(dash);                    // the SSID is not part of the hash
    quint16 hash = 0x73e2;
    for (int i = 0; i < call.length(); ++i) {
        const quint16 c = quint16(quint8(call.at(i).toLatin1()));
        if (i % 2 == 0) hash = quint16(hash ^ quint16(c << 8));
        else            hash = quint16(hash ^ c);
    }
    return QString::number(hash & 0x7fff);
}