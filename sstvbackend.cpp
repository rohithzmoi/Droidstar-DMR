#include "sstvbackend.h"

#include <QCoreApplication>
#include <QDateTime>
#include <QEvent>
#include <QDir>
#include <QFile>
#include <QFont>
#include <QPainter>
#include <QStandardPaths>
#include <QUrl>

namespace {

// Übernimmt fertige Dekoder-Zeilen in den Frame-Puffer; liefert den neuen Stand.
int sstvCopyReadyRows(sstv_decoder_t *d, int modeId, int lastRows, QImage *frame)
{
    if (modeId < 0 || !frame || frame->isNull()) return lastRows;
    int ready = sstv_decoder_rows_ready(d);
    if (ready <= lastRows) return lastRows;
    if (ready > frame->height()) ready = frame->height();
    const int copied = sstv_decoder_read_rows(d, lastRows, ready - lastRows,
                    reinterpret_cast<uint32_t *>(frame->bits())
                    + qint64(lastRows) * frame->width());
    return (copied < 0) ? lastRows : qMin(ready, lastRows + copied);
}

} // namespace

SstvBackend::SstvBackend(QObject *parent)
    : QObject(parent)
{
    m_pollTimer.setInterval(100);
    connect(&m_pollTimer, &QTimer::timeout, this, &SstvBackend::pollDecoder);
    // QCoreApplication::installTranslator()/removeTranslator() send LanguageChange to the
    // application object; watch it so the cached status line follows a UI language switch.
    if (QCoreApplication::instance())
        QCoreApplication::instance()->installEventFilter(this);
}

bool SstvBackend::eventFilter(QObject *watched, QEvent *event)
{
    if (event->type() == QEvent::LanguageChange && watched == QCoreApplication::instance()
        && m_statusFn)
        applyStatusText(m_statusFn());
    return QObject::eventFilter(watched, event);
}

SstvBackend::~SstvBackend()
{
    if (m_decoder)
        sstv_decoder_destroy(static_cast<sstv_decoder_t *>(m_decoder));
}

void SstvBackend::setRxSampleRate(int sampleRate)
{
    if (sampleRate < 8000 || sampleRate > 96000) return;
    if (sampleRate == m_sampleRate) return;
    m_sampleRate = sampleRate;
    if (m_decoder) {
        sstv_decoder_destroy(static_cast<sstv_decoder_t *>(m_decoder));
        m_decoder = sstv_decoder_create(m_sampleRate);
        sstv_decoder_set_forced_mode(static_cast<sstv_decoder_t *>(m_decoder),
                    m_forcedModeId);
    }
}

int SstvBackend::modeIdFromName(const QString &name)
{
    const QString n = name.trimmed();
    if (n == QLatin1String("Robot 36"))   return SSTV_MODE_ROBOT36;
    if (n == QLatin1String("Robot 72"))   return SSTV_MODE_ROBOT72;
    if (n == QLatin1String("Scottie 1"))  return SSTV_MODE_SCOTTIE1;
    if (n == QLatin1String("Scottie 2"))  return SSTV_MODE_SCOTTIE2;
    if (n == QLatin1String("Scottie DX")) return SSTV_MODE_SCOTTIEDX;
    if (n == QLatin1String("Martin 1"))   return SSTV_MODE_MARTIN1;
    if (n == QLatin1String("Martin 2"))   return SSTV_MODE_MARTIN2;
    if (n == QLatin1String("Martin 3"))   return SSTV_MODE_MARTIN3;
    if (n == QLatin1String("Martin 4"))   return SSTV_MODE_MARTIN4;
    if (n == QLatin1String("PD50"))       return SSTV_MODE_PD50;
    if (n == QLatin1String("PD90"))       return SSTV_MODE_PD90;
    if (n == QLatin1String("PD120"))      return SSTV_MODE_PD120;
    if (n == QLatin1String("PD160"))      return SSTV_MODE_PD160;
    if (n == QLatin1String("PD180"))      return SSTV_MODE_PD180;
    if (n == QLatin1String("PD240"))      return SSTV_MODE_PD240;
    if (n == QLatin1String("PD290"))      return SSTV_MODE_PD290;
    return -1;
}

QString SstvBackend::modeName(int modeId)
{
    switch (modeId) {
    case SSTV_MODE_ROBOT36:  return QStringLiteral("Robot 36");
    case SSTV_MODE_ROBOT72:  return QStringLiteral("Robot 72");
    case SSTV_MODE_SCOTTIE1: return QStringLiteral("Scottie 1");
    case SSTV_MODE_SCOTTIE2: return QStringLiteral("Scottie 2");
    case SSTV_MODE_SCOTTIEDX:return QStringLiteral("Scottie DX");
    case SSTV_MODE_MARTIN1:  return QStringLiteral("Martin 1");
    case SSTV_MODE_MARTIN2:  return QStringLiteral("Martin 2");
    case SSTV_MODE_MARTIN3:  return QStringLiteral("Martin 3");
    case SSTV_MODE_MARTIN4:  return QStringLiteral("Martin 4");
    case SSTV_MODE_PD50:     return QStringLiteral("PD50");
    case SSTV_MODE_PD90:     return QStringLiteral("PD90");
    case SSTV_MODE_PD120:    return QStringLiteral("PD120");
    case SSTV_MODE_PD160:    return QStringLiteral("PD160");
    case SSTV_MODE_PD180:    return QStringLiteral("PD180");
    case SSTV_MODE_PD240:    return QStringLiteral("PD240");
    case SSTV_MODE_PD290:    return QStringLiteral("PD290");
    default:                 return QStringLiteral("?"); // -1 / unbekannt
    }
}

void SstvBackend::setModeByName(const QString &modeNameStr)
{
    // "Automatik (VIS)": keinen Modus erzwingen - der Decoder erkennt
    // den Modus selbst aus der VIS-Kennung.
    if (modeNameStr.trimmed().startsWith(QLatin1String("Automatik"))) {
        m_forcedModeId = -1;
        if (m_decoder)
            sstv_decoder_set_forced_mode(static_cast<sstv_decoder_t *>(m_decoder), -1);
        return;
    }
    const int id = modeIdFromName(modeNameStr);
    if (id < 0) return;
    m_forcedModeId = id;
    // Der Decoder bleibt beim erzwungenen Modus im Header-Hunt, ignoriert
    // aber die VIS-Auswertung - hilft bei gestörtem VIS (QRM/QSB).
    if (m_decoder)
        sstv_decoder_set_forced_mode(static_cast<sstv_decoder_t *>(m_decoder), id);
}

void SstvBackend::startRx()
{
    if (m_rxActive) return;
    if (!m_decoder) m_decoder = sstv_decoder_create(m_sampleRate);
    if (!m_decoder) {
        setStatusTr([] { return tr("Could not create the SSTV decoder."); });
        return;
    }
    sstv_decoder_set_forced_mode(static_cast<sstv_decoder_t *>(m_decoder),
                    m_forcedModeId);
    sstv_decoder_reset(static_cast<sstv_decoder_t *>(m_decoder));
    {
        QMutexLocker lock(&m_mutex);
        m_pcm.clear();
    }
    m_rxModeId = -1;
    m_lastRows = 0;
    m_frame = QImage();
    m_rxActive = true;
    m_pollTimer.start();
    setStatusTr([] { return tr("Receiving – waiting for an SSTV transmission …"); });
}

void SstvBackend::stopRx()
{
    if (!m_rxActive) return;
    m_rxActive = false;
    m_pollTimer.stop();
    if (m_decoder)
        sstv_decoder_reset(static_cast<sstv_decoder_t *>(m_decoder));
    {
        QMutexLocker lock(&m_mutex);
        m_pcm.clear();
    }
    setStatusTr(nullptr);
}

void SstvBackend::feedRxSamples(const qint16 *samples, int count)
{
    if (!m_rxActive || !samples || count <= 0) return;
    QVector<float> block(count);
    for (int i = 0; i < count; ++i)
        block[i] = samples[i] / 32768.0f;
    QMutexLocker lock(&m_mutex);
    m_pcm += block;
    // Sicherheitsventil: max. 60 s unverarbeitetes Audio halten
    const int maxSamples = m_sampleRate * 60;
    if (m_pcm.size() > maxSamples)
        m_pcm.remove(0, m_pcm.size() - maxSamples);
}

QImage &SstvBackend::frameBuffer(int modeId)
{
    const sstv_mode_t *m = (modeId >= 0) ? sstv_mode_get(modeId) : nullptr;
    if (!m) {
        static QImage nullFrame;
        return nullFrame;
    }
    // Format_ARGB32 ist 0xAARRGGBB row-major auf Little-Endian - genau das
    // Format, das der Codec verlangt (Android/Windows/x86/ARM: alles LE).
    if (m_frame.isNull() || m_frame.width() != m->width || m_frame.height() != m->height)
        m_frame = QImage(m->width, m->height, QImage::Format_ARGB32);
    return m_frame;
}

void SstvBackend::feedRxPcm(const QByteArray &pcm)
{
    const int count = pcm.size() / static_cast<int>(sizeof(qint16));
    if (count > 0)
        feedRxSamples(reinterpret_cast<const qint16 *>(pcm.constData()), count);
}

void SstvBackend::setStatusTr(std::function<QString()> fn)
{
    m_statusFn = std::move(fn);
    applyStatusText(m_statusFn ? m_statusFn() : QString());
}

void SstvBackend::applyStatusText(const QString &text)
{
    if (m_statusText == text) return;
    m_statusText = text;
    emit statusTextChanged(m_statusText);
}

void SstvBackend::publishPreview(bool finalFrame)
{
    if (m_frame.isNull()) return;
    // Live-Vorschau hoechstens alle 500 ms neu schreiben, Endbild immer
    const qint64 now = QDateTime::currentMSecsSinceEpoch();
    if (!finalFrame && m_previewSeq > 0 && now - m_lastPreviewMs < 500) return;

    const QDir dir(QStandardPaths::writableLocation(QStandardPaths::TempLocation));
    const QString path = dir.filePath(QStringLiteral("sstv_preview_%1.png").arg(++m_previewSeq));
    if (m_frame.save(path, "PNG")) {
        m_lastPreviewMs = now;
        if (!m_previewPath.isEmpty() && m_previewPath != path)
            QFile::remove(m_previewPath);
        m_previewPath = path;
        m_previewUrl = QUrl::fromLocalFile(path).toString();
        emit previewUrlChanged(m_previewUrl);
    }
}

void SstvBackend::pollDecoder()
{
    if (!m_rxActive || !m_decoder) return;
    auto *d = static_cast<sstv_decoder_t *>(m_decoder);

    // Puffer Leo fern: gepuffertes Audio in einem Rutsch in den Decoder
    QVector<float> block;
    {
        QMutexLocker lock(&m_mutex);
        block.swap(m_pcm);
    }
    if (!block.isEmpty())
        sstv_decoder_push(d, block.constData(), block.size());

    const int status = sstv_decoder_status(d);
    const int mode = sstv_decoder_mode(d);

    if (status == SSTV_STATUS_LEADER) {
        setStatusTr([] { return tr("Calibration header received …"); });
        return;
    }
    if (status == SSTV_STATUS_VIS) {
        setStatusTr([] { return tr("Reading mode identifier (VIS) ..."); });
        return;
    }
    if (status == SSTV_STATUS_IMAGE && mode >= 0) {
        if (mode != m_rxModeId) { m_rxModeId = mode; m_lastRows = 0; }
        QImage &frame = frameBuffer(mode);
        m_lastRows = sstvCopyReadyRows(d, mode, m_lastRows, &frame);

        // Re-Sync kann bereits übernommene Zeilen verfeinert haben: ab der
        // tiefsten umgeschriebenen Zeile nachziehen ("re-reads from there").
        int rw, minRewritten = -1;
        while ((rw = sstv_decoder_take_rewritten_row(d)) >= 0) {
            if (rw < m_lastRows && (minRewritten < 0 || rw < minRewritten))
                minRewritten = rw;
        }
        if (minRewritten >= 0 && m_lastRows > minRewritten) {
            sstv_decoder_read_rows(d, minRewritten, m_lastRows - minRewritten,
                    reinterpret_cast<uint32_t *>(frame.bits())
                    + qint64(minRewritten) * frame.width());
        }

        const QString name = modeName(mode);
        const int rows = m_lastRows, height = frame.height();
        const int quality = qRound(sstv_decoder_quality(d) * 100.0f);
        setStatusTr([name, rows, height, quality] {
            return tr("%1 – line %2/%3 – quality %4 %").arg(name).arg(rows).arg(height).arg(quality);
        });
        publishPreview(false);
        return;
    }
    if (status == SSTV_STATUS_DONE || status == SSTV_STATUS_ABORTED) {
        // Zeilen, die im selben Push wie das Bildende fertig werden, noch
        // übernehmen - sonst fehlen sie im gespeicherten Bild.
        QImage &frame = frameBuffer(mode);
        m_lastRows = sstvCopyReadyRows(d, mode, m_lastRows, &frame);
        publishPreview(true);
        if (status == SSTV_STATUS_DONE)
            emit imageReceived(m_previewUrl, modeName(m_rxModeId));
        const QString name = modeName(m_rxModeId);
        const bool done = (status == SSTV_STATUS_DONE), partial = (m_lastRows > 0);
        setStatusTr([name, done, partial] {
            return done ? tr("Image complete (%1)").arg(name)
                        : (partial ? tr("Transmission aborted – partial image saved")
                                   : tr("No image received (signal lost)"));
        });
        sstv_decoder_reset(d);
        m_lastRows = 0;
        return;
    }
}

// Schreibt Rufzeichen, Datum und optionalen Gruss unten ins Bild.
// Wird nach dem Skalieren auf die Modusgroesse aufgerufen, damit die
// Schrift zur Bildaufloesung passt (Robot 36 wie PD290).
//
// Darstellung: EIN durchgehender, dunkler Balken unten, weisse fette
// Schrift - bewusst KEIN Kasten pro Zeile (weisse Kaesten mit schwarzer
// Schrift sehen wie markierten Text aus).
QImage SstvBackend::applyOverlay(const QImage &in) const
{
    QImage out = in.convertToFormat(QImage::Format_ARGB32);
    QPainter p(&out);
    const int w = out.width();
    const int h = out.height();
    const int fs = qMax(9, h / 20);          // Schriftgroesse relativ zur Bildhoehe
    const int pad = fs / 2;
    const int lineH = fs + pad;

    QFont f = p.font();
    f.setPixelSize(fs);
    f.setBold(true);
    p.setFont(f);

    const QString dateLine = QStringLiteral("%1   %2")
                    .arg(m_callsign.isEmpty() ? QStringLiteral("SSTV") : m_callsign)
                    .arg(QDateTime::currentDateTime().toString(QStringLiteral("dd.MM.yyyy HH:mm")));
    const QString greet = m_greeting.trimmed();
    const int barH = (greet.isEmpty() ? 1 : 2) * lineH + pad;

    // Der Balken ueber die volle Bildbreite, halbtransparent dunkel
    p.fillRect(QRect(0, h - barH, w, barH), QColor(0, 0, 0, 160));
    p.setPen(Qt::white);

    // Obere Zeile: Grusstext (falls gesetzt), untere Zeile: Rufzeichen + Datum
    int y = h - barH + pad;
    if (!greet.isEmpty()) {
        p.drawText(QRect(pad, y, w - 2 * pad, lineH),
                   Qt::AlignLeft | Qt::AlignVCenter | Qt::TextWordWrap, greet);
        y += lineH;
    }
    p.drawText(QRect(pad, y, w - 2 * pad, lineH),
               Qt::AlignLeft | Qt::AlignVCenter, dateLine);
    p.end();
    return out;
}

bool SstvBackend::encodeImage(const QString &modeNameStr, const QImage &image,
                    int sampleRate)
{
    // TX braucht einen konkreten Modus - "Automatik" kann nicht kodieren
    // und wuerde stillschweigend nichts senden.
    QString txMode = modeNameStr;
    if (txMode.trimmed().startsWith(QLatin1String("Automatik")))
        txMode = QStringLiteral("Robot 36");

    const int modeId = modeIdFromName(txMode);
    const sstv_mode_t *m = (modeId >= 0) ? sstv_mode_get(modeId) : nullptr;
    if (!m || image.isNull()) return false;

    // Der Encoder verlangt exakt die Modusmasse: proportional skalieren und
    // mittig auf eine schwarze Canvas setzen. Qt::IgnoreAspectRatio wuerde
    // stauchen (z. B. 4:3-Foto auf Martin/Scottie mit 320x256 = 5:4).
    QImage src = image.convertToFormat(QImage::Format_ARGB32);
    if (src.width() != m->width || src.height() != m->height) {
        QImage canvas(m->width, m->height, QImage::Format_ARGB32);
        canvas.fill(Qt::black);
        const QImage fitted = src.scaled(m->width, m->height,
                    Qt::KeepAspectRatio, Qt::SmoothTransformation);
        QPainter p(&canvas);
        p.drawImage((m->width - fitted.width()) / 2,
                    (m->height - fitted.height()) / 2, fitted);
        p.end();
        src = canvas;
    }

    // Rufzeichen/Datum/Gruss erst nach dem Skalieren einblenden, damit die
    // Schrift zur endgueltigen Bildaufloesung passt.
    src = applyOverlay(src);

    const int n = sstv_encode_num_samples(modeId, sampleRate);
    if (n < 0) return false;
    m_txSamples.resize(n);
    const int written = sstv_encode(modeId,
                    reinterpret_cast<const uint32_t *>(src.constBits()),
                    m->width, m->height, sampleRate, 0.8f /* Amplitude */,
                    m_txSamples.data(), n);
    if (written != n) {
        m_txSamples.clear();
        return false;
    }
    m_txSampleRate = sampleRate;
    emit txImageEncoded(txMode);
    return true;
}

QVector<float> SstvBackend::takeTxSamples(int *sampleRate)
{
    if (sampleRate) *sampleRate = m_txSampleRate;
    return std::move(m_txSamples); // leert den Puffer
}