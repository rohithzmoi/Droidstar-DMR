/*
    EchoLink QSO mode for DroitStar (own implementation, GSM 06.10 via libgsm).

    Audio : UDP 5198, RTP-like header (12 bytes, version byte 0xC0,
            PT 0x03) + 4 GSM frames of 33 bytes each (4 x 20 ms = 80 ms)
    Ctrl  : UDP 5199, RTCP RR + SDES (keepalive every 10 s) or RR + BYE

    This program is free software: you can redistribute it and/or modify
    it under the terms of the GNU General Public License as published by
    the Free Software Foundation, either version 3 of the License, or
    (at your option) any later version.
*/
#include "echolink.h"
#include <QtEndian>
#include <QDebug>
#include <cstring>

namespace {
const int EL_GSM_FRAME_BYTES   = 33;
const int EL_GSM_FRAME_SAMPLES = 160;
const int EL_FRAMES_PER_PACKET = 4;
const int EL_RTP_HEADER        = 12;
const int EL_AUDIO_PAYLOAD     = EL_GSM_FRAME_BYTES * EL_FRAMES_PER_PACKET;   // 132
const int EL_CONNECT_INTERVAL  = 3000;   // SDES repeat while CONNECTING
const int EL_KEEPALIVE_MS      = 10000;  // SDES keepalive while the connection is up
const int EL_MAX_CONNECT_TRIES = 5;
const int EL_TIMEOUT_TICKS     = 5;      // 5 x 10 s without SDES = connection gone
const int EL_RX_END_TICKS      = 50;     // 50 x 20 ms without audio = transmission finished

// RTCP
const unsigned char EL_RTP_VERSION = 3;  // EchoLink peculiarity: version 3 instead of 2
const unsigned char RTCP_SR   = 200;
const unsigned char RTCP_RR   = 201;
const unsigned char RTCP_SDES = 202;
const unsigned char RTCP_BYE  = 203;
const unsigned char SDES_END   = 0;
const unsigned char SDES_CNAME = 1;
const unsigned char SDES_NAME  = 2;
const unsigned char SDES_EMAIL = 3;
const unsigned char SDES_PHONE = 4;
const unsigned char SDES_PRIV  = 8;

void append_rr(QByteArray &p)
{
    // empty Receiver Report as prefix (RTP-compliant)
    p.append(char(EL_RTP_VERSION << 6));
    p.append(char(RTCP_RR));
    p.append(char(0));
    p.append(char(1));
    p.append(4, char(0));     // SSRC 0
}

void append_item(QByteArray &p, unsigned char type, const QByteArray &text)
{
    const QByteArray t = text.left(255);
    p.append(char(type));
    p.append(char(t.size()));
    p.append(t);
}

// Write the length (in 32-bit words minus 1) into the subpacket header starting at 'start'
void finish_subpacket(QByteArray &p, int start)
{
    while ((p.size() - start) & 3) p.append(char(0));
    const int len = ((p.size() - start) / 4) - 1;
    p[start + 2] = char((len >> 8) & 0xFF);
    p[start + 3] = char(len & 0xFF);
}
}

EchoLink::EchoLink()
{
    m_mode = "ECHOLINK";
    std::memset(m_txbuf, 0, sizeof(m_txbuf));
}

EchoLink::~EchoLink()
{
    if (!m_byeSent) send_disconnect();
    if (m_gsmEnc) { gsm_destroy(m_gsmEnc); m_gsmEnc = nullptr; }
    if (m_gsmDec) { gsm_destroy(m_gsmDec); m_gsmDec = nullptr; }
    if (m_ctrl) {
        m_ctrl->disconnect();
        m_ctrl->close();
        delete m_ctrl;
        m_ctrl = nullptr;
    }
}

void EchoLink::setup_audio()
{
    if (!m_gsmEnc) m_gsmEnc = gsm_create();
    if (!m_gsmDec) m_gsmDec = gsm_create();

    if (!m_audio) {
        m_audio = new AudioEngine(m_audioin, m_audioout);
        m_audio->init();
        m_audio->set_agc(m_pendingAgc);
        m_audio->set_input_volume(m_pendingInVol / m_attenuation);
        m_audio->set_output_volume(m_pendingOutVol);
    }
    if (!m_txtimer) {
        m_txtimer = new QTimer(this);
        m_txtimer->setTimerType(Qt::PreciseTimer);
        connect(m_txtimer, &QTimer::timeout, this, &EchoLink::transmit);
    }
    if (!m_rxtimer) {
        m_rxtimer = new QTimer(this);
        connect(m_rxtimer, &QTimer::timeout, this, &EchoLink::rx_tick);
    }
}

void EchoLink::hostname_lookup(QHostInfo info)
{
    qDebug() << "EchoLink hostname_lookup:" << info.hostName() << info.addresses() << info.errorString();
    m_address = QHostAddress();
    for (const QHostAddress &a : info.addresses()) {
        if (a.protocol() == QAbstractSocket::IPv4Protocol) {
            m_address = a;
            break;
        }
    }
    if (info.error() != QHostInfo::NoError || m_address.isNull()) {
        set_disconnected("EchoLink: station address not found");
        return;
    }
    if (m_modeinfo.callsign.trimmed().isEmpty()) {
        set_disconnected("EchoLink: no callsign configured");
        return;
    }

    m_audioPort = (m_modeinfo.port > 0 && m_modeinfo.port < 65535) ? quint16(m_modeinfo.port) : 5198;
    m_ctrlPort = quint16(m_audioPort + 1);

    setup_audio();

    m_udp = new QUdpSocket(this);
    if (!m_udp->bind(QHostAddress::AnyIPv4, 5198, QUdpSocket::ShareAddress | QUdpSocket::ReuseAddressHint)) {
        emit update_log("EchoLink: UDP port 5198 busy, using random port (station may not answer)");
        m_udp->bind(QHostAddress::AnyIPv4, 0);
    }
    connect(m_udp, &QUdpSocket::readyRead, this, &EchoLink::audio_ready_read);

    m_ctrl = new QUdpSocket(this);
    if (!m_ctrl->bind(QHostAddress::AnyIPv4, 5199, QUdpSocket::ShareAddress | QUdpSocket::ReuseAddressHint)) {
        emit update_log("EchoLink: UDP port 5199 busy, using random port (station may not answer)");
        m_ctrl->bind(QHostAddress::AnyIPv4, 0);
    }
    connect(m_ctrl, &QUdpSocket::readyRead, this, &EchoLink::ctrl_ready_read);

    m_remoteCall = m_refname;
    m_modeinfo.gw = m_refname;
    m_modeinfo.status = CONNECTING;
    m_sdesTries = 0;
    m_idleSdesTicks = 0;
    m_byeSent = false;
    m_txseq = 0;

    m_ping_timer = new QTimer(this);
    connect(m_ping_timer, &QTimer::timeout, this, &EchoLink::keepalive);
    m_ping_timer->start(EL_CONNECT_INTERVAL);

    emit update_log(QString("EchoLink: connecting to %1 (%2)").arg(m_refname, m_address.toString()));
    emit update(m_modeinfo);
    send_sdes();
}

QByteArray EchoLink::make_sdes() const
{
    QByteArray p;
    append_rr(p);
    const int start = p.size();
    const quint16 ver = quint16((EL_RTP_VERSION << 14) | RTCP_SDES | (1 << 8));
    p.append(char(ver >> 8));
    p.append(char(ver & 0xFF));
    p.append(2, char(0));     // length, filled in later
    p.append(4, char(0));     // SSRC 0

    const QByteArray call = m_modeinfo.callsign.trimmed().toUpper().toLatin1();
    const QByteArray name = (m_name.isEmpty() ? QString("DroitStar") : m_name).toLatin1();
    append_item(p, SDES_CNAME, "CALLSIGN");
    append_item(p, SDES_NAME, call.leftJustified(15, ' ') + name);
    append_item(p, SDES_EMAIL, "CALLSIGN");
    append_item(p, SDES_PHONE, "08:30");
    Q_UNUSED(SDES_PRIV);
    p.append(char(SDES_END));
    p.append(char(0));
    finish_subpacket(p, start);
    return p;
}

QByteArray EchoLink::make_bye() const
{
    QByteArray p;
    append_rr(p);
    const int start = p.size();
    const quint16 ver = quint16((EL_RTP_VERSION << 14) | RTCP_BYE | (1 << 8));
    p.append(char(ver >> 8));
    p.append(char(ver & 0xFF));
    p.append(2, char(0));
    p.append(4, char(0));
    const QByteArray reason("jan2002");
    p.append(char(reason.size()));
    p.append(reason);
    finish_subpacket(p, start);
    return p;
}

void EchoLink::send_sdes()
{
    if (!m_ctrl || m_address.isNull()) return;
    m_ctrl->writeDatagram(make_sdes(), m_address, m_ctrlPort);
}

void EchoLink::send_info()
{
    if (!m_udp || m_address.isNull()) return;
    QString info = m_modeinfo.callsign.trimmed().toUpper() + "\n"
                   + (m_location.isEmpty() ? QString() : (m_location + "\n"))
                   + "DroitStar (DroidStar fork) - EchoLink client\n";
    info.replace('\n', '\r');
    QByteArray d("oNDATA\r");
    d += info.toLatin1();
    d.append(char(0));
    m_udp->writeDatagram(d, m_address, m_audioPort);
}

void EchoLink::keepalive()
{
    if (m_modeinfo.status == CONNECTING) {
        if (++m_sdesTries >= EL_MAX_CONNECT_TRIES) {
            m_ping_timer->stop();
            set_disconnected(QString("EchoLink: no answer from %1").arg(m_refname));
            return;
        }
        send_sdes();
        return;
    }
    if (m_modeinfo.status == CONNECTED_RW) {
        if (++m_idleSdesTicks >= EL_TIMEOUT_TICKS) {
            m_ping_timer->stop();
            set_disconnected(QString("EchoLink: connection to %1 timed out").arg(m_remoteCall));
            return;
        }
        send_sdes();
    }
}

bool EchoLink::is_bye(const QByteArray &p) const
{
    const unsigned char *b = reinterpret_cast<const unsigned char *>(p.constData());
    const unsigned char *end = b + p.size();
    if (p.size() < 4) return false;
    const int v = (b[0] >> 6) & 3;
    if ((v != EL_RTP_VERSION && v != 1 && v != 2) || (b[1] != RTCP_SR && b[1] != RTCP_RR)) return false;
    while (b + 4 <= end) {
        if (b[1] == RTCP_BYE) return true;
        const int len = (qFromBigEndian<quint16>(b + 2) + 1) * 4;
        if (len <= 0) break;
        b += len;
    }
    return false;
}

bool EchoLink::parse_sdes_name(const QByteArray &p, QString &out) const
{
    const unsigned char *b = reinterpret_cast<const unsigned char *>(p.constData());
    const unsigned char *end = b + p.size();
    while (b + 4 <= end) {
        const int len = (qFromBigEndian<quint16>(b + 2) + 1) * 4;
        if (len <= 0 || b + len > end) break;
        if (b[1] == RTCP_SDES && (b[0] & 0x1F) > 0) {
            const unsigned char *cp = b + 8;
            const unsigned char *lp = b + len;
            while (cp + 2 <= lp) {
                const unsigned char type = cp[0];
                const unsigned char ilen = cp[1];
                if (type == SDES_END || cp + 2 + ilen > lp) break;
                if (type == SDES_NAME) {
                    out = QString::fromLatin1(reinterpret_cast<const char *>(cp + 2), ilen);
                    return true;
                }
                cp += 2 + ilen;
            }
            return false;
        }
        b += len;
    }
    return false;
}

void EchoLink::ctrl_ready_read()
{
    while (m_ctrl && m_ctrl->hasPendingDatagrams()) {
        QByteArray d(int(m_ctrl->pendingDatagramSize()), 0);
        QHostAddress from;
        quint16 port = 0;
        m_ctrl->readDatagram(d.data(), d.size(), &from, &port);
        if (from.toIPv4Address() != m_address.toIPv4Address()) continue;   // ignore foreign stations

        if (is_bye(d)) {
            m_byeSent = true;     // remote side has ended - no own BYE needed
            if (m_ping_timer) m_ping_timer->stop();
            set_disconnected(QString("EchoLink: %1 disconnected").arg(m_remoteCall));
            return;
        }
        QString name;
        if (parse_sdes_name(d, name)) {
            m_idleSdesTicks = 0;
            const QString call = name.section(' ', 0, 0, QString::SectionSkipEmpty).trimmed();
            if (!call.isEmpty()) m_remoteCall = call;
            if (m_modeinfo.status != CONNECTED_RW) {
                m_modeinfo.status = CONNECTED_RW;
                m_modeinfo.gw = m_remoteCall;
                if (m_ping_timer) m_ping_timer->start(EL_KEEPALIVE_MS);
                send_sdes();
                send_info();
                emit update_log(QString("EchoLink: connected to %1 (%2)").arg(m_remoteCall, name.simplified()));
                emit update(m_modeinfo);
            }
        }
    }
}

void EchoLink::audio_ready_read()
{
    while (m_udp && m_udp->hasPendingDatagrams()) {
        QByteArray d(int(m_udp->pendingDatagramSize()), 0);
        QHostAddress from;
        quint16 port = 0;
        m_udp->readDatagram(d.data(), d.size(), &from, &port);
        if (from.toIPv4Address() != m_address.toIPv4Address()) continue;
        if (d.isEmpty()) continue;
        if (static_cast<unsigned char>(d.at(0)) == 0xC0) handle_audio(d);
        else handle_text(d);
    }
}

void EchoLink::handle_audio(const QByteArray &d)
{
    if (d.size() < EL_RTP_HEADER + EL_AUDIO_PAYLOAD) return;
    if (static_cast<unsigned char>(d.at(1)) != 0x03) return;      // only GSM (not Speex 0x96)
    if (!m_gsmDec || !m_audio) return;

    // Audio from the remote station also counts as a sign of life
    m_idleSdesTicks = 0;
    if (m_modeinfo.status == CONNECTING) {
        m_modeinfo.status = CONNECTED_RW;
        if (m_ping_timer) m_ping_timer->start(EL_KEEPALIVE_MS);
        emit update(m_modeinfo);
    }

    int16_t pcm[EL_FRAMES_PER_PACKET * EL_GSM_FRAME_SAMPLES];
    const unsigned char *payload = reinterpret_cast<const unsigned char *>(d.constData()) + EL_RTP_HEADER;
    for (int f = 0; f < EL_FRAMES_PER_PACKET; ++f) {
        gsm_decode(m_gsmDec, const_cast<gsm_byte *>(payload + f * EL_GSM_FRAME_BYTES),
                   reinterpret_cast<gsm_signal *>(pcm + f * EL_GSM_FRAME_SAMPLES));
    }

    if (m_tx) return;                    // half duplex like FMF: do not play back while PTT is pressed

    if (m_modeinfo.stream_state != STREAMING && m_modeinfo.stream_state != STREAM_NEW) {
        m_audio->start_playback();
        m_modeinfo.src = m_remoteCall;
        m_modeinfo.gw2 = m_remoteCall;
        m_modeinfo.streamid = ++m_rxstreamseq;
        m_modeinfo.stream_state = STREAM_NEW;
        emit update(m_modeinfo);
    }
    else if (m_modeinfo.stream_state == STREAM_NEW) {
        m_modeinfo.stream_state = STREAMING;
    }
    m_rxidle = 0;
    if (!m_rxtimer->isActive()) m_rxtimer->start(20);

    for (int f = 0; f < EL_FRAMES_PER_PACKET; ++f)
        m_audio->write(pcm + f * EL_GSM_FRAME_SAMPLES, EL_GSM_FRAME_SAMPLES);
    emit update_output_level(m_audio->level());
}

void EchoLink::handle_text(const QByteArray &d)
{
    if (!d.startsWith("oNDATA")) return;
    QByteArray body = d.mid(6);
    if (body.endsWith('\0')) body.chop(1);
    if (body.startsWith('\r')) {
        // Station info text (station description, participant list for conferences)
        QString info = QString::fromLatin1(body.mid(1));
        info.replace('\r', '\n');
        m_modeinfo.netmsg = info.trimmed().left(512);
        emit update(m_modeinfo);
    }
    else {
        // Chat: "CALL>text"
        QString chat = QString::fromLatin1(body).trimmed();
        chat.replace('\r', ' ');
        emit update_log("EchoLink chat: " + chat.left(256));
    }
}

void EchoLink::rx_tick()
{
    if (++m_rxidle > EL_RX_END_TICKS) {
        m_rxtimer->stop();
        if (m_audio) m_audio->stop_playback();
        if (m_modeinfo.stream_state == STREAMING || m_modeinfo.stream_state == STREAM_NEW) {
            m_modeinfo.stream_state = STREAM_END;
            emit update(m_modeinfo);
        }
        m_modeinfo.stream_state = STREAM_IDLE;
        emit update_output_level(0);
        emit update(m_modeinfo);
    }
}

void EchoLink::transmit()
{
    if (!m_tx) {                    // PTT released: pad the remainder and send
        if (m_txfill > 0 && m_txfill < EL_FRAMES_PER_PACKET) {
            std::memset(m_txbuf + m_txfill * EL_GSM_FRAME_SAMPLES, 0,
                        sizeof(int16_t) * EL_GSM_FRAME_SAMPLES * (EL_FRAMES_PER_PACKET - m_txfill));
            m_txfill = EL_FRAMES_PER_PACKET;
        }
        if (m_txfill != EL_FRAMES_PER_PACKET) {
            m_txfill = 0;
            m_txtimer->stop();
            if (m_audio) m_audio->stop_capture();
            m_modeinfo.stream_state = STREAM_IDLE;
            emit update_output_level(0);
            emit update(m_modeinfo);
            return;
        }
    }
    else {
        if (!m_audio || !m_audio->read(m_txbuf + m_txfill * EL_GSM_FRAME_SAMPLES, EL_GSM_FRAME_SAMPLES))
            return;
        ++m_txfill;
        emit update_output_level(m_audio->level());
        if (m_txfill < EL_FRAMES_PER_PACKET) return;
    }

    m_txfill = 0;
    if (!m_udp || !m_gsmEnc || m_address.isNull() || m_modeinfo.status != CONNECTED_RW) return;

    QByteArray d(EL_RTP_HEADER + EL_AUDIO_PAYLOAD, char(0));
    unsigned char *p = reinterpret_cast<unsigned char *>(d.data());
    p[0] = 0xC0;                    // version byte like EchoLink
    p[1] = 0x03;                    // PT GSM
    qToBigEndian<quint16>(m_txseq++, p + 2);
    // time (4) and ssrc (4) remain 0
    for (int f = 0; f < EL_FRAMES_PER_PACKET; ++f) {
        gsm_encode(m_gsmEnc, reinterpret_cast<gsm_signal *>(m_txbuf + f * EL_GSM_FRAME_SAMPLES),
                   p + EL_RTP_HEADER + f * EL_GSM_FRAME_BYTES);
    }
    m_udp->writeDatagram(d, m_address, m_audioPort);
}

void EchoLink::set_disconnected(const QString &why)
{
    m_modeinfo.status = DISCONNECTED;
    if (m_rxtimer) m_rxtimer->stop();
    if (m_audio) m_audio->stop_playback();
    m_modeinfo.stream_state = STREAM_IDLE;
    emit update_output_level(0);
    emit update_log(why);
    emit update(m_modeinfo);
}

void EchoLink::send_disconnect()
{
    if (m_byeSent) return;
    m_byeSent = true;
    if (!m_ctrl || m_address.isNull()) return;
    const QByteArray bye = make_bye();
    m_ctrl->writeDatagram(bye, m_address, m_ctrlPort);
    m_ctrl->writeDatagram(bye, m_address, m_ctrlPort);   // UDP: repeat once
}
