// sstvimagefit.cpp
#include "sstvimagefit.h"

#include <QPainter>

namespace SstvImageFit {

QSize modeImageSize(const QString &modeName)
{
    const QString n = modeName.toLower();

    if (n.contains("robot"))            // Robot 36 / Robot 72
        return QSize(320, 240);
    if (n.contains("scottie") || n.contains("martin"))
        return QSize(320, 256);         // Scottie 1/2/DX, Martin 1-4
    if (n.startsWith("pd"))             // PD 50 ... PD 290
        return QSize(640, 496);

    return QSize(320, 240);             // Fallback
}

QImage fitToSize(const QImage &src, const QSize &targetSize, const QColor &fillColor)
{
    if (src.isNull() || targetSize.isEmpty())
        return QImage();

    // 1) Größtmögliche Größe bei UNVERÄNDERTEM Seitenverhältnis
    //    (Qt::KeepAspectRatio passt nur ein, es wird nichts verzerrt)
    const QImage scaled = src.scaled(targetSize, Qt::KeepAspectRatio,
                                     Qt::SmoothTransformation);

    // 2) Leinwand in exakter SSTV-Framegröße anlegen und füllen
    QImage canvas(targetSize, QImage::Format_RGB32);
    canvas.fill(fillColor);

    // 3) skaliertes Bild mittig einsetzen
    QPainter p(&canvas);
    p.setRenderHint(QPainter::SmoothPixmapTransform, true);
    p.drawImage((targetSize.width()  - scaled.width())  / 2,
                (targetSize.height() - scaled.height()) / 2,
                scaled);
    p.end();

    return canvas;
}

} // namespace SstvImageFit