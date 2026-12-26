#ifndef SSTVBACKEND_H
#define SSTVBACKEND_H

#include <QObject>
#include <QByteArray>
#include <QImage>
#include <QMutex>
#include <QString>
#include <QTimer>
#include <QVector>
#include <functional>

// C-Codec (rein C11, Header haben eigene extern-"C"-Guards)
#include "sstv.h"
#include "sstv_modes.h"

// Qt-Wrapper um den SSTVAF-Codec (third_party/sstvaf/sstv_lib).
//
// RX: FMF::sstvPcm(QByteArray) wird per Qt::QueuedConnection auf
//     feedRxPcm() verbunden (siehe DroidStar::process_connect); ein
//     interner Timer pollt den Decoder und liefert Bild-URL + Statuszeile
//     als Signale.
// TX: encodeImage() erzeugt SSTV-Audio (float, -1..1) fuer den Opus-
//     Sendepfad; die App-Klasse holt es per takeTxSamples() ab.
//
// MainPage.qml ruft (mit typeof-Guard) page.droidstarRef.sstvSetMode /
// sstvSetRxActive / sstvTransmitImage auf und hoert auf die Signale
// sstvPreviewUrlChanged / sstvStatusTextChanged der App-Klasse - diese
// leitet hierher weiter.
class SstvBackend : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString previewUrl READ previewUrl NOTIFY previewUrlChanged)
    Q_PROPERTY(QString statusText READ statusText NOTIFY statusTextChanged)

public:
    explicit SstvBackend(QObject *parent = nullptr);
    ~SstvBackend() override;

    QString previewUrl() const { return m_previewUrl; }
    QString statusText() const { return m_statusText; }

    // Vor startRx() rufen, falls der FMF-Empfang nicht mit 48000 Hz laeuft
    // (Decoder wird neu angelegt). SSTV-Toene liegen bei 1100..2300 Hz,
    // also funktionieren alle ueblichen Raten ab 8000 Hz.
    Q_INVOKABLE void setRxSampleRate(int sampleRate);

    // Einstiegspunkte fuer die App-Klasse (QML-Weiterleitung):
    Q_INVOKABLE void setModeByName(const QString &modeName); // z. B. "Robot 36"
    Q_INVOKABLE void startRx();
    Q_INVOKABLE void stopRx();
    Q_INVOKABLE bool isRxActive() const { return m_rxActive; }

    // TX: Bild beliebiger Groesse in SSTV-Audio fuer den Modus umwandeln
    // (wird bei Bedarf auf die exakten Modusmasse skaliert).
    Q_INVOKABLE bool encodeImage(const QString &modeName, const QImage &image,
                                 int sampleRate = 48000);
    // Encodiertes Audio abholen (leert den Puffer).
    QVector<float> takeTxSamples(int *sampleRate = nullptr);

    // Einblendung beim Senden: Rufzeichen + Datum + Gruss
    void setCallsign(const QString &callsign)
    { m_callsign = callsign.trimmed(); }
    void setGreeting(const QString &greeting) { m_greeting = greeting; }

    // Datei-Ablage fuer empfangene Bilder
    QString sstvSaveDir() const { return m_saveDir; }
    void setSaveDir(const QString &dir);

    // Interner Kern: rohe s16le-Samples in den Empfangspuffer legen.
    void feedRxSamples(const qint16 *samples, int count);

public slots:
    // Vom FMF-Empfangspfad per Qt::QueuedConnection verbunden
    // (FMF::sstvPcm). PCM s16le, mono; thread-sicher, die Samples werden
    // gepuffert und vom Poll-Timer in den Decoder geschoben.
    void feedRxPcm(const QByteArray &pcm);

signals:
    void sstvSaveDirChanged();
    void previewUrlChanged(const QString &url);
    void statusTextChanged(const QString &text);
    void imageReceived(const QString &previewUrl, const QString &modeName);
    void txImageEncoded(const QString &modeName);

protected:
    bool eventFilter(QObject *watched, QEvent *event) override;

private slots:
    void pollDecoder();

private:
    static int modeIdFromName(const QString &name);
    static QString modeName(int modeId);
    QImage &frameBuffer(int modeId);
    void setStatusTr(std::function<QString()> fn);  // tr() text, rebuilt on language switch
    void applyStatusText(const QString &text);
    void publishPreview(bool finalFrame);
    QImage applyOverlay(const QImage &in) const;

    QString m_saveDir;
    QString defaultSaveDir() const;
    bool saveReceivedImage(const QImage &img);

    // Overlay-Texte fuer die eigene Aussendung
    QString m_callsign;
    QString m_greeting;

    void *m_decoder = nullptr;   // sstv_decoder_t*
    int m_sampleRate = 48000;
    int m_forcedModeId = -1;     // -1 = automatische VIS-Erkennung
    bool m_rxActive = false;
    int m_rxModeId = -1;         // vom Decoder erkannte Modus-ID
    int m_lastRows = 0;
    int m_previewSeq = 0;
    qint64 m_lastPreviewMs = 0;
    QString m_previewPath;
    QString m_previewUrl;
    QString m_statusText;
    std::function<QString()> m_statusFn;
    QTimer m_pollTimer;
    QMutex m_mutex;
    QVector<float> m_pcm;        // Puffer feedRxPcm -> pollDecoder
    QImage m_frame;              // Empfangspuffer (Format_ARGB32 = 0xAARRGGBB)
    QVector<float> m_txSamples;
    int m_txSampleRate = 48000;
};

#endif // SSTVBACKEND_H