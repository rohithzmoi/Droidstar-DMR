#include "fmf.h"
#include <QMessageAuthenticationCode>
#include <QCryptographicHash>
#include <QDataStream>
#include <QJsonDocument>
#include <QJsonObject>
#include <QDateTime>
#include <QtEndian>
#include <QDebug>
#include "agc.h"

// Message types (SvxReflector v2, cross-checked with Latry)
enum : quint16 {
    MSG_HEARTBEAT           = 1,
    MSG_PROTO_VER           = 5,
    MSG_PROTO_VER_DOWNGRADE = 6,
    MSG_AUTH_CHALLENGE      = 10,
    MSG_AUTH_RESPONSE       = 11,
    MSG_AUTH_OK             = 12,
    MSG_ERROR               = 13,
    MSG_SERVER_INFO         = 100,
    MSG_TALKER_START        = 104,
    MSG_TALKER_STOP         = 105,
    MSG_SELECT_TG           = 106,
    MSG_NODE_INFO           = 111
};

// UDP message types
enum : quint16 {
    UDP_HEARTBEAT = 1,
    UDP_AUDIO     = 101,
    UDP_FLUSH     = 102,
    UDP_FLUSHED   = 103
};

FMF::FMF()
{
    m_mode = "FMF";
}

FMF::~FMF()
{
    if (m_dec) { opus_decoder_destroy(m_dec); m_dec = nullptr; }
    if (m_enc) { opus_encoder_destroy(m_enc); m_enc = nullptr; }
    if (m_sstvDec) { opus_decoder_destroy(m_sstvDec); m_sstvDec = nullptr; }
    if (m_sstvEnc) { opus_encoder_destroy(m_sstvEnc); m_sstvEnc = nullptr; }

    if (m_udp) {
        m_udp->close();
        delete m_udp;
        m_udp = nullptr;
    }
    if (m_tcp) {
        m_tcp->disconnect();
        m_tcp->abort();
        delete m_tcp;
        m_tcp = nullptr;
    }
}

void FMF::setup_audio()
{
    int err = 0;
    // 8 kHz = audio engine format; Opus decodes every stream at 8 kHz
    if (!m_dec) m_dec = opus_decoder_create(8000, 1, &err);
    if (!m_enc) {
        m_enc = opus_encoder_create(8000, 1, OPUS_APPLICATION_VOIP, &err);
        if (m_enc) {
            opus_encoder_ctl(m_enc, OPUS_SET_BITRATE(16000));
            opus_encoder_ctl(m_enc, OPUS_SET_SIGNAL(OPUS_SIGNAL_VOICE));
        }
    }
    // 48 kHz fullband only for SSTV: receive (m_sstvDec) and transmit (m_sstvEnc)
    if (!m_sstvDec) m_sstvDec = opus_decoder_create(48000, 1, &err);
    if (!m_sstvEnc) {
        m_sstvEnc = opus_encoder_create(48000, 1, OPUS_APPLICATION_AUDIO, &err);
        if (m_sstvEnc) {
            opus_encoder_ctl(m_sstvEnc, OPUS_SET_BITRATE(96000));
            opus_encoder_ctl(m_sstvEnc, OPUS_SET_SIGNAL(OPUS_SIGNAL_MUSIC));
            opus_encoder_ctl(m_sstvEnc, OPUS_SET_MAX_BANDWIDTH(OPUS_BANDWIDTH_FULLBAND));
        }
    }
    qDebug() << "FMF opus dec=" << (m_dec != nullptr) << "enc=" << (m_enc != nullptr)
             << "sstvDec=" << (m_sstvDec != nullptr)
             << "sstvEnc=" << (m_sstvEnc != nullptr) << "err=" << err;

    if (!m_audio) {
        m_audio = new AudioEngine(m_audioin, m_audioout);
        m_audio->init();
        m_audio->set_agc(m_pendingAgc);
        m_audio->set_input_volume(m_pendingInVol / m_attenuation);
        m_audio->set_output_volume(m_pendingOutVol);
    }
    m_rxAgc.setEnabled(true);
    m_rxAgc.setMaxGain(8.0f);   // approx. +18 dB against the known RX deficit

    if (!m_txtimer) {
        m_txtimer = new QTimer(this);
        m_txtimer->setTimerType(Qt::PreciseTimer);
        connect(m_txtimer, &QTimer::timeout, this, &FMF::transmit);
    }
    if (!m_rxtimer) {
        m_rxtimer = new QTimer(this);
        connect(m_rxtimer, &QTimer::timeout, this, &FMF::rx_tick);
    }
}
void FMF::transmit()
{
    // SSTV transmission: pump frames from the PCM buffer instead of from the microphone.
    if (m_sstvTxActive) {
        const int total = m_sstvTxBuf.size() / 2;
        if (m_sstvTxPos >= total) {          // image fully sent
            m_sstvTxActive = false;
            m_sstvTxPos = 0;
            send_udp(UDP_FLUSH);             // stream end as with PTT
            m_txtimer->stop();
            m_modeinfo.stream_state = STREAM_IDLE;
            emit update_output_level(0);
            emit update(m_modeinfo);
            emit update_log("FM-Funknetz: SSTV transmission finished");
            emit txFinished();  // <<< NEW
            return;
        }
        if (!m_udp || !m_tcp || !m_sstvEnc
            || m_udp->state() != QAbstractSocket::BoundState) return;

        const int16_t *src = reinterpret_cast<const int16_t *>(m_sstvTxBuf.constData());
        const int remain = total - m_sstvTxPos;
        const int chunk = qMin(960, remain); // 20 ms at 48 kHz

        int16_t frame[960];                  // pad the last frame with 0
        for (int i = 0; i < 960; ++i)
            frame[i] = (i < chunk) ? src[m_sstvTxPos + i] : 0;

        unsigned char opusBuf[1275];
        const int n = opus_encode(m_sstvEnc, frame, 960, opusBuf, sizeof(opusBuf));
        if (n <= 0) return;

        QByteArray d;
        QDataStream o(&d, QIODevice::WriteOnly);
        o.setByteOrder(QDataStream::BigEndian);
        o << static_cast<quint16>(UDP_AUDIO) << static_cast<quint16>(m_clientid)
          << static_cast<quint16>(m_udpseq++) << static_cast<quint16>(n);
        o.writeRawData(reinterpret_cast<const char *>(opusBuf), n);
        m_udp->writeDatagram(d, m_tcp->peerAddress(), m_tcp->peerPort());

        int peak = 0;                    // level for the meter
        for (int i = 0; i < chunk; ++i)
            peak = qMax(peak, qAbs(int(frame[i])));
        emit update_output_level(double(peak) / 32768.0);

        m_sstvTxPos += chunk;
        if (m_sstvTxPos % 240000 == 0) {          // <- curly braces!
            qDebug() << "[SSTV TX] progress:" << (m_sstvTxPos / 48000) << "s of" << (total / 48000) << "s";
            emit txProgress(m_sstvTxPos / 48000, total / 48000);   // <<< MUST be here
        }
        return;
    }

    if (!m_tx) {                    // PTT released: send end
        send_udp(UDP_FLUSH);
        m_txtimer->stop();
        if (m_audio) m_audio->stop_capture();
        m_modeinfo.stream_state = STREAM_IDLE;
        emit update_output_level(0);
        emit update(m_modeinfo);
        return;
    }

    int16_t pcm[160];                  // 20 ms at 8 kHz
    if (!m_audio || !m_enc || !m_audio->read(pcm, 160)) return;

    unsigned char opus[400];
    int n = opus_encode(m_enc, pcm, 160, opus, sizeof(opus));
    if (n <= 0 || !m_udp || !m_tcp) return;

    QByteArray d;
    QDataStream o(&d, QIODevice::WriteOnly);
    o.setByteOrder(QDataStream::BigEndian);
    o << static_cast<quint16>(UDP_AUDIO) << m_clientid << m_udpseq++
      << static_cast<quint16>(n);
    o.writeRawData(reinterpret_cast<const char*>(opus), n);
    m_udp->writeDatagram(d, m_tcp->peerAddress(), m_tcp->peerPort());

    int peak = 0;                    // level for the meter: real frame peak
    for (int i = 0; i < 160; ++i)
        peak = qMax(peak, qAbs(int(pcm[i])));
    emit update_output_level(double(peak) / 32768.0);
}

void FMF::rx_tick()
{
    // approx. 300 ms without audio packet = talker finished
    if (++m_rxidle > 15) {
        m_rxtimer->stop();
        if (m_audio) m_audio->stop_playback();
        if (m_modeinfo.stream_state == STREAMING) {
            m_modeinfo.stream_state = STREAM_END;   // streamid stays the one from STREAM_NEW
            emit update(m_modeinfo);
        }
        m_modeinfo.stream_state = STREAM_IDLE;
        emit update_output_level(0);
        emit update(m_modeinfo);
    }
}

void FMF::put_bytes(QDataStream &s, const QByteArray &b)
{
    s << static_cast<quint16>(b.size());
    s.writeRawData(b.constData(), b.size());
}

void FMF::hostname_lookup(QHostInfo info)
{
    qDebug() << "FMF hostname_lookup:" << info.hostName() << info.addresses() << info.errorString();
    if (info.error() != QHostInfo::NoError || info.addresses().isEmpty()) {
        m_modeinfo.status = DISCONNECTED;
        emit update_log("FM-Funknetz: host not found");
        emit update(m_modeinfo);
        return;
    }

    // take the first IPv4 address (UDP is bound to AnyIPv4)
    m_address = QHostAddress();
    for (const QHostAddress &a : info.addresses()) {
        if (a.protocol() == QAbstractSocket::IPv4Protocol) {
            m_address = a;
            break;
        }
    }
    if (m_address.isNull()) {
        m_modeinfo.status = DISCONNECTED;
        emit update_log("FM-Funknetz: no IPv4 address found");
        emit update(m_modeinfo);
        return;
    }

    setup_audio();   // initialize Opus + AudioEngine before UDP packets arrive

    m_rxbuf.clear();
    m_udpseq = 0;
    m_clientid = 0;

    m_udp = new QUdpSocket(this);
    connect(m_udp, &QUdpSocket::readyRead, this, &FMF::udp_ready_read);

    m_tcp = new QTcpSocket(this);
    connect(m_tcp, &QTcpSocket::connected, this, &FMF::tcp_connected);
    connect(m_tcp, &QTcpSocket::readyRead, this, &FMF::tcp_ready_read);
    connect(m_tcp, &QTcpSocket::disconnected, this, &FMF::tcp_disconnected);
    connect(m_tcp, &QAbstractSocket::errorOccurred, this, &FMF::tcp_error);

    m_ping_timer = new QTimer(this);
    connect(m_ping_timer, &QTimer::timeout, this, &FMF::heartbeat);

    m_tcp->connectToHost(m_address, m_modeinfo.port > 0 ? m_modeinfo.port : 5300);
}

void FMF::tcp_connected()
{
    qDebug() << "FMF TCP connected";
    emit update_log("FM-Funknetz: TCP connected, sending protocol version");

    if (m_udp) {
        m_udp->bind(QHostAddress::AnyIPv4, 0);
    }

    QByteArray f;
    QDataStream s(&f, QIODevice::WriteOnly);
    s.setByteOrder(QDataStream::BigEndian);
    s << static_cast<quint16>(2) << static_cast<quint16>(0);   // v2.0
    send_msg(MSG_PROTO_VER, f);
}

void FMF::send_msg(quint16 type, const QByteArray &fields)
{
    if (!m_tcp || m_tcp->state() != QAbstractSocket::ConnectedState) return;
    QByteArray payload;
    QDataStream p(&payload, QIODevice::WriteOnly);
    p.setByteOrder(QDataStream::BigEndian);
    p << type;
    p.writeRawData(fields.constData(), fields.size());

    QByteArray frame;
    QDataStream fr(&frame, QIODevice::WriteOnly);
    fr.setByteOrder(QDataStream::BigEndian);
    fr << static_cast<quint32>(payload.size());
    fr.writeRawData(payload.constData(), payload.size());
    m_tcp->write(frame);
}

void FMF::send_udp(quint16 type)
{
    if (!m_udp || !m_tcp) return;
    if (m_udp->state() != QAbstractSocket::BoundState) return;
    QByteArray d;
    QDataStream o(&d, QIODevice::WriteOnly);
    o.setByteOrder(QDataStream::BigEndian);
    o << type << static_cast<quint16>(m_clientid)
      << static_cast<quint16>(m_udpseq++);
    m_udp->writeDatagram(d, m_tcp->peerAddress(), m_tcp->peerPort());

    qDebug() << "FMF UDP tx type=" << type
             << "cid=" << m_clientid
             << "state=" << m_udp->state();
}

void FMF::send_node_info()
{
    QJsonObject j;
    j["sw"] = "SvxLink";
    j["swVer"] = "1.8.0";
    j["callsign"] = "DN9CB-TRX";
    QByteArray json = QJsonDocument(j).toJson(QJsonDocument::Compact);

    QByteArray f;
    QDataStream o(&f, QIODevice::WriteOnly);
    o.setByteOrder(QDataStream::BigEndian);
    put_bytes(o, json);
    send_msg(MSG_NODE_INFO, f);
}

void FMF::tcp_ready_read()
{
    m_rxbuf.append(m_tcp->readAll());
    while (m_rxbuf.size() >= 4) {
        QDataStream ls(m_rxbuf.left(4));
        ls.setByteOrder(QDataStream::BigEndian);
        quint32 len = 0;
        ls >> len;
        if (len > 65536) {
            m_rxbuf.clear();
            m_tcp->abort();
            return;
        }
        if (m_rxbuf.size() < static_cast<int>(4 + len)) break;
        QByteArray msg = m_rxbuf.mid(4, len);
        m_rxbuf.remove(0, 4 + len);
        handle_msg(msg);
    }
}

void FMF::handle_msg(const QByteArray &msg)
{
    qDebug() << "FMF rx type=" << (msg.size() >= 2 ? qFromBigEndian<quint16>(msg.constData()) : 0)
    << "hex=" << msg.toHex();
    QDataStream s(msg);
    s.setByteOrder(QDataStream::BigEndian);
    quint16 type = 0;
    s >> type;

    switch (type) {
    case MSG_AUTH_CHALLENGE: {
        quint16 n = 0;
        s >> n;
        QByteArray challenge(n, 0);
        s.readRawData(challenge.data(), n);
        QByteArray digest = QMessageAuthenticationCode::hash(
            challenge, m_password.toUtf8(), QCryptographicHash::Sha1);

        QByteArray f;
        QDataStream o(&f, QIODevice::WriteOnly);
        o.setByteOrder(QDataStream::BigEndian);
        put_bytes(o, QByteArray("DN9CB-TRX"));
        put_bytes(o, digest);
        send_msg(MSG_AUTH_RESPONSE, f);
        break;
    }
    case MSG_AUTH_OK:
        emit update_log("FM-Funknetz: Login OK, waiting for SERVER_INFO");
        break;
    case MSG_SERVER_INFO: {
        quint16 reserved = 0;
        s >> reserved >> m_clientid;
        m_modeinfo.status = CONNECTED_RW;
        send_node_info();
        if (m_tg) {
            QByteArray f;
            QDataStream o(&f, QIODevice::WriteOnly);
            o.setByteOrder(QDataStream::BigEndian);
            o << static_cast<quint32>(m_tg);
            send_msg(MSG_SELECT_TG, f);
            qDebug() << "FMF SELECT_TG sent: TG=" << m_tg;
        }
        if (m_ping_timer) m_ping_timer->start(5000);
        send_udp(UDP_HEARTBEAT);
        emit update_log(QString("FM-Funknetz: connected, ClientID %1, TG %2")
                            .arg(m_clientid).arg(m_tg));
        emit update(m_modeinfo);
        break;
    }
    case MSG_ERROR: {
        quint16 n = 0;
        s >> n;
        QByteArray t(n, 0);
        s.readRawData(t.data(), n);
        emit update_log("FM-Funknetz: server error: " + QString::fromLatin1(t));
        break;
    }
    case MSG_PROTO_VER_DOWNGRADE:
        emit update_log("FM-Funknetz: server requires a different protocol version");
        m_tcp->abort();
        break;
    case MSG_TALKER_START:
    case MSG_TALKER_STOP: {
        quint32 tg = 0;
        quint16 n = 0;
        s >> tg >> n;
        if (msg.size() < 8 + int(n)) {
            qDebug() << "FMF TALKER: incomplete message, length=" << n;
            break;
        }
        QByteArray cs(n, 0);
        s.readRawData(cs.data(), n);
        const QString call = QString::fromUtf8(cs).trimmed();

        qDebug() << "FMF TALKER parsed:"
                 << "type=" << type
                 << "tg=" << tg
                 << "call=" << call;

        if (type == MSG_TALKER_START) {
            m_modeinfo.src = call;
            m_modeinfo.dstid = tg;
            m_modeinfo.gw2 = QString::number(tg);

            // If UDP audio arrived before the TCP TALKER_START,
            // pass the updated talker info on to the UI
            // without triggering a second STREAM_NEW log entry.
            emit update(m_modeinfo);
        }
        emit update_log(QString("FM-Funknetz: Talker %1 (TG %2) %3")
                            .arg(call).arg(tg)
                            .arg(type == MSG_TALKER_START ? "START" : "STOP"));
        break;
    }
    case MSG_HEARTBEAT:
    case MSG_PROTO_VER:
    default:
        break;
    }
}

void FMF::udp_ready_read()
{
    while (m_udp && m_udp->hasPendingDatagrams()) {
        QByteArray d(int(m_udp->pendingDatagramSize()), 0);
        m_udp->readDatagram(d.data(), d.size());
        if (d.size() < 6) continue;                 // Header: type, clientId, seq
        quint16 type = qFromBigEndian<quint16>(d.constData());
        if (type == UDP_AUDIO) {
            if (d.size() < 8) continue;
            quint16 len = qFromBigEndian<quint16>(d.constData() + 6);
            if (d.size() < 8 + len) continue;
            const unsigned char *pkt =
                reinterpret_cast<const unsigned char*>(d.constData()) + 8;

            // 1) SSTV path: 48 kHz - the decoder in SstvBackend expects
            //    48000 Hz and now also gets 48 kHz samples
            if (m_sstvDec && (m_tg == 26599 || m_tg == 265990)) {
                int16_t pcm48[5760];                // up to 120 ms at 48 kHz
                int n48 = opus_decode(m_sstvDec, pkt, len, pcm48, 5760, 0);
                if (n48 > 0)
                    emit sstvPcm(QByteArray(
                        reinterpret_cast<const char *>(pcm48),
                        n48 * static_cast<int>(sizeof(int16_t))));
            }

            // 2) loudspeaker path: 8 kHz as before
            if (!m_dec) continue;
            int16_t pcm[960];                    // up to 120 ms buffer
            int n = opus_decode(m_dec, pkt, len, pcm, 960, 0);
            if (n <= 0) continue;

            // mute the loudspeaker on the SSTV talkgroups (26599/265990)
            // and during our own SSTV transmission: decode yes,
            // play back no.
            if (m_tx || m_sstvTxActive || !m_audio
                || m_tg == 26599 || m_tg == 265990) continue;

            if (m_modeinfo.stream_state != STREAMING && m_modeinfo.stream_state != STREAM_NEW) {
                m_audio->start_playback();
                m_modeinfo.streamid = ++m_rxstreamseq;
                m_modeinfo.stream_state = STREAM_NEW;
                emit update(m_modeinfo);
            }
            m_rxidle = 0;
            if (!m_rxtimer->isActive()) m_rxtimer->start(20);

            m_rxAgc.process(pcm, n);             // NEW: RX AGC before playback
            for (int i = 0; i + 160 <= n; i += 160)
                m_audio->write(pcm + i, 160);
            emit update_output_level(m_audio->level());
        }
    }
}

void FMF::heartbeat()
{
    send_msg(MSG_HEARTBEAT);
    send_udp(UDP_HEARTBEAT);
}

void FMF::tcp_disconnected()
{
    qDebug() << "FMF TCP disconnected";
    if (m_sstvTxActive) {                 // NEW: cleanly abort a running SSTV transmission
        m_sstvTxActive = false;
        m_sstvTxBuf.clear();
        m_sstvTxPos = 0;
        if (m_txtimer) m_txtimer->stop();
        m_modeinfo.stream_state = STREAM_IDLE;
        emit update_output_level(0);
        emit txFinished();                // also resets the flag in DroidStar
        emit update_log("FM-Funknetz: SSTV transmission aborted due to disconnect");
    }
    m_modeinfo.status = DISCONNECTED;
}

void FMF::tcp_error(QAbstractSocket::SocketError)
{
    qDebug() << "FMF TCP error:" << m_tcp->errorString();
    if (m_tcp) emit update_log("FM-Funknetz: " + m_tcp->errorString());
}

void FMF::select_tg(quint32 tg)
{
    // As at login after MSG_SERVER_INFO: only send MSG_SELECT_TG, no audio/TX.
    if (tg == 0 || !m_tcp || m_tcp->state() != QAbstractSocket::ConnectedState
        || m_modeinfo.status != CONNECTED_RW) {
        return;
    }
    m_tg = tg;
    QByteArray f;
    QDataStream o(&f, QIODevice::WriteOnly);
    o.setByteOrder(QDataStream::BigEndian);
    o << static_cast<quint32>(m_tg);
    send_msg(MSG_SELECT_TG, f);
    qDebug() << "FMF SELECT_TG (runtime) sent: TG=" << m_tg;
    emit update_log(QString("FM-Funknetz: talkgroup changed to TG %1").arg(m_tg));
}

void FMF::send_disconnect()
{
    if (m_tcp) m_tcp->disconnectFromHost();
}
void FMF::sstv_tx_start(QByteArray pcm, int sampleRate)
{
    qDebug() << "[SSTV TX] sstv_tx_start:" << "bytes=" << pcm.size() << "rate=" << sampleRate;
    if (pcm.isEmpty()) return;
    if (!m_udp || !m_tcp || m_tcp->state() != QAbstractSocket::ConnectedState
        || m_modeinfo.status != CONNECTED_RW || !m_sstvEnc) {
        emit update_log("FM-Funknetz: SSTV send without active connection ignored");
        return;
    }
    if (m_tx) {
        emit update_log("FM-Funknetz: SSTV send during PTT not possible");
        return;
    }
    if (m_sstvTxActive) {
        emit update_log("FM-Funknetz: SSTV transmission already running");
        return;
    }

    if (sampleRate != 48000) {         // e.g. 8000 -> 48000, linear
        const int inSamples = pcm.size() / 2;
        const int16_t *in = reinterpret_cast<const int16_t *>(pcm.constData());
        const double step = double(sampleRate) / 48000.0;
        const int outSamples = int(double(inSamples) / step);
        QByteArray out(outSamples * 2, 0);
        int16_t *o = reinterpret_cast<int16_t *>(out.data());
        double pos = 0.0;
        for (int i = 0; i < outSamples; ++i) {
            const int i0 = int(pos);
            const int i1 = qMin(i0 + 1, inSamples - 1);
            const double frac = pos - double(i0);
            const double s = double(in[i0]) * (1.0 - frac) + double(in[i1]) * frac;
            o[i] = int16_t(qBound(-32768.0, s, 32767.0));
            pos += step;
        }
        m_sstvTxBuf = out;
    }
    else {
        m_sstvTxBuf = pcm;             // 48 kHz directly - no loss of quality
    }

    m_sstvTxPos = 0;
    m_sstvTxActive = true;
    m_modeinfo.stream_state = TRANSMITTING;
    emit update(m_modeinfo);
    if (m_txtimer) m_txtimer->start(20);   // transmit() pumps the buffer
    emit update_log(QString("FM-Funknetz: SSTV transmission started (%1 s)")
                        .arg(m_sstvTxBuf.size() / 2 / 48000));
}

void FMF::sstv_tx_stop()
{
    if (!m_sstvTxActive) return;
    m_sstvTxBuf.clear();
    m_sstvTxPos = 0;
    m_sstvTxActive = false;   // next tick falls into the end path (UDP_FLUSH)
    emit txFinished();        // NEW: release the abort in DroidStar too
}