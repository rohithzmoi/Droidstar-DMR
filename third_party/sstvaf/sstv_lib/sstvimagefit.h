// sstvimagefit.h
#ifndef SSTVIMAGEFIT_H
#define SSTVIMAGEFIT_H

#include <QImage>
#include <QSize>
#include <QColor>

namespace SstvImageFit {

// SSTV-Framegröße je Modus – EINE zentrale, einfach änderbare Stelle.
// Die case-IDs an die Reihenfolge eurer Modusauswahl (MainPage/SSTVAF) anpassen.
QSize modeImageSize(const QString &modeName);

// Skaliert src so, dass es komplett in targetSize passt, OHNE das
// Seitenverhältnis zu verändern. Der Rest wird mit fillColor gefüllt.
QImage fitToSize(const QImage &src, const QSize &targetSize,
                 const QColor &fillColor = Qt::black);

} // namespace SstvImageFit

#endif // SSTVIMAGEFIT_H