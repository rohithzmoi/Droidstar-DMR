/*
    EchoLink directory client for DroitStar (own implementation).
    Protocol reference: open-source EchoLink implementations (SvxLink/Qtel).

    This program is free software: you can redistribute it and/or modify
    it under the terms of the GNU General Public License as published by
    the Free Software Foundation, either version 3 of the License, or
    (at your option) any later version.
*/
#ifndef ECHOLINKDIRECTORY_H
#define ECHOLINKDIRECTORY_H

#include <QObject>
#include <QTcpSocket>
#include <QTimer>
#include <QStringList>
#include <QVariantList>
#include <QVector>

class EchoLinkDirectory : public QObject
{
    Q_OBJECT
public:
    struct Station {
        QString call;
        QString type;        // "user", "link", "repeater", "conference"
        QString description; // description without [ON hh:mm]
        QString status;      // "ON", "BUSY" or ""
        QString time;        // hh:mm from the status
        int nodeId = 0;
        QString ip;
    };

    explicit EchoLinkDirectory(QObject *parent = nullptr);
    ~EchoLinkDirectory();

    void setCredentials(const QString &call, const QString &password, const QString &location);
    void setServers(const QStringList &servers);

    // Login (ONLINE) and then fetch the station list
    void refresh();
    // OFF message to the server (on shutdown)
    void goOffline();

    bool busy() const { return m_state != Idle; }
    QString lastError() const { return m_lastError; }
    QString serverMessage() const { return m_message; }
    qint64 lastOkMs() const { return m_lastOkMs; }
    const QVector<Station> &stations() const { return m_stations; }
    QVariantList stationsAsVariantList() const;
    const Station *findStation(const QString &callOrNode) const;

    static QString typeForCall(const QString &call);

signals:
    void stationsUpdated();
    void error(QString msg);
    void busyChanged();

private slots:
    void onConnected();
    void onReadyRead();
    void onDisconnected();
    void onSocketError(QAbstractSocket::SocketError);
    void onTimeout();
    void onKeepalive();

private:
    enum State { Idle, LoggingIn, Listing, LoggingOff };
    void startStep(State s);
    void connectCurrent();
    void finishWithError(const QString &msg);
    void tryNextServer(const QString &why);
    bool parseList(const QByteArray &data);
    QByteArray loginCommand(const char *statusPart) const;

    QTcpSocket *m_sock = nullptr;
    QTimer m_timeout;
    QTimer m_keepalive;
    State m_state = Idle;
    QStringList m_servers;
    int m_serverIdx = 0;
    int m_serverTries = 0;
    QByteArray m_buf;
    bool m_gotOk = false;

    QString m_call;
    QString m_password;
    QString m_location;

    QVector<Station> m_stations;
    QString m_lastError;
    QString m_message;
    qint64 m_lastOkMs = 0;
};

#endif // ECHOLINKDIRECTORY_H
