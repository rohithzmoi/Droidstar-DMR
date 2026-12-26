#ifndef FMF_H
#define FMF_H

#include "mode.h"
#include "agc.h"
#include <QTcpSocket>
#include <QUdpSocket>
#include <opus/opus.h>

class FMF : public Mode
{
    Q_OBJECT

public:
    FMF();
    ~FMF();

    void send_disconnect() override;

    void set_fmf_params(QString password, uint32_t tg) override
    {
        m_password = password;
        m_tg = tg;
    }

public slots:
    void hostname_lookup(QHostInfo) override;
    void select_tg(quint32 tg);   // talkgroup change on an open connection (MSG_SELECT_TG), no TX
    void sstv_tx_start(QByteArray pcm, int sampleRate);  // SSTV image audio into the FMF stream
    void sstv_tx_stop();
signals:
    void sstvPcm(const QByteArray &pcm);
    // SSTV TX progress (emitted in the FMF thread, Qt delivers it thread-safely)
    void txProgress(int elapsedSec, int totalSec);
    void txFinished();
private slots:
    void tcp_connected();
    void tcp_ready_read();
    void tcp_disconnected();
    void tcp_error(QAbstractSocket::SocketError);
    void udp_ready_read();
    void heartbeat();
    void transmit();
    void rx_tick();

private:
    void send_msg(quint16 type, const QByteArray &fields = QByteArray());
    void handle_msg(const QByteArray &msg);
    void send_udp(quint16 type);
    void send_node_info();
    static void put_bytes(QDataStream &s, const QByteArray &b);
    void setup_audio();

    OpusDecoder *m_dec = nullptr;
    Agc m_rxAgc;            // NEW
    OpusEncoder *m_enc = nullptr;
    OpusEncoder *m_sstvEnc = nullptr;   // 48 kHz, AUDIO mode - SSTV frames only
    OpusDecoder *m_sstvDec = nullptr;   // 48 kHz - SSTV receive path only
    int m_rxidle = 0;

    QTcpSocket *m_tcp = nullptr;
    QUdpSocket *m_udp = nullptr;
    QByteArray m_rxbuf;
    QString m_password;
    uint32_t m_tg = 0;
    quint16 m_clientid = 0;
    quint16 m_udpseq = 0;
    quint32 m_rxstreamseq = 0;

    QByteArray m_sstvTxBuf;      // s16le @ 48000 Hz, ready encoded
    bool m_sstvTxActive = false;
    int m_sstvTxPos = 0;
};

#endif // FMF_H