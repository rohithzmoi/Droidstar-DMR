/*
    EchoLink QSO mode for DroitStar (own implementation, GSM 06.10 via libgsm).
    Protocol reference: open-source EchoLink implementations (SvxLink/Qtel).

    This program is free software: you can redistribute it and/or modify
    it under the terms of the GNU General Public License as published by
    the Free Software Foundation, either version 3 of the License, or
    (at your option) any later version.
*/
#ifndef ECHOLINK_H
#define ECHOLINK_H

#include "mode.h"
#include <QUdpSocket>
#include "third_party/gsm/gsm.h"

class EchoLink : public Mode
{
    Q_OBJECT

public:
    EchoLink();
    ~EchoLink();

    void send_disconnect() override;

    void set_echolink_params(QString password, QString location, QString name) override
    {
        m_password = password;
        m_location = location;
        m_name = name;
    }

public slots:
    void hostname_lookup(QHostInfo) override;

private slots:
    void audio_ready_read();
    void ctrl_ready_read();
    void keepalive();
    void transmit();
    void rx_tick();

private:
    void setup_audio();
    QByteArray make_sdes() const;
    QByteArray make_bye() const;
    void send_sdes();
    void send_info();
    bool parse_sdes_name(const QByteArray &p, QString &out) const;
    bool is_bye(const QByteArray &p) const;
    void handle_audio(const QByteArray &d);
    void handle_text(const QByteArray &d);
    void set_disconnected(const QString &why);

    QUdpSocket *m_ctrl = nullptr;     // RTCP, port 5199 (audio via Mode::m_udp, port 5198)
    gsm m_gsmEnc = nullptr;
    gsm m_gsmDec = nullptr;
    QString m_password;
    QString m_location;
    QString m_name;
    QString m_remoteCall;
    quint16 m_audioPort = 5198;
    quint16 m_ctrlPort = 5199;
    quint16 m_txseq = 0;
    int m_sdesTries = 0;
    int m_rxidle = 0;
    int m_idleSdesTicks = 0;          // keepalive ticks since the last SDES from the remote station
    quint32 m_rxstreamseq = 0;
    bool m_byeSent = false;
    int16_t m_txbuf[4 * 160];
    int m_txfill = 0;
};

#endif // ECHOLINK_H