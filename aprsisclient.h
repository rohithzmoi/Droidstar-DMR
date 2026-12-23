#pragma once
// APRS-IS-Client (Port von AprsIsClient.kt): QTcpSocket, Login mit klassischem
// Passcode-Hash, Host-Rotation bei Verbindungsfehler, 3-s-Reconnect bei EOF,
// Zeilenempfang (Zeilen mit # sind Serverkommandos), TX als US-ASCII mit CRLF.
#include <QObject>
#include <QTcpSocket>
#include <QStringList>
#include <QTimer>

class AprsIsClient : public QObject {
    Q_OBJECT
public:
    explicit AprsIsClient(QObject *parent = nullptr);

    void setCredentials(const QStringList &hosts, quint16 port, const QString &loginCall,
                        const QString &passcode, const QString &filter);
    void start();
    void stop();
    bool isConnected() const { return m_socket->state() == QAbstractSocket::ConnectedState; }
    bool isVerified() const { return m_verified; }

    // klassischer APRS-IS-Passcode-Hash (Companion.passcode() im Original)
    static QString passcode(const QString &callSign);

public slots:
    void sendBeacon(const QString &body);            // CALL>APRS,TCPIP*:<body>
    void sendMessage(const QString &to, const QString &text, const QString &msgNo);
    void sendAck(const QString &to, const QString &msgNo);
    void setFilter(const QString &filter);           // live nachsenden

signals:
    void connectedTo(const QString &host);
    void disconnected();
    void lineReceived(const QString &line);          // Datenzeilen ohne '#'
    void logMessage(const QString &msg);
    void verifiedChanged(bool verified);

private slots:
    void onConnected();
    void onReadyRead();
    void onError(QAbstractSocket::SocketError error);
    void onDisconnected();

private:
    void connectCurrent();
    void scheduleReconnect(bool rotateHost);
    void sendLine(const QString &line);
    void sendRaw(const QString &raw);

    QTcpSocket *m_socket = nullptr;
    QTimer m_reconnectTimer;
    QStringList m_hosts;
    quint16 m_port = 14580;
    QString m_loginCall, m_passcode, m_filter;
    int m_hostIdx = 0;
    bool m_verified = false;
    bool m_connected = false;
    bool m_userStop = false;
};