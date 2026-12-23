#pragma once
// TX formatting (port of Aprs.kt): lat()/lon() as %02d%05.2f and %03d%05.2f,
// positionBody(...) with optional course/speed and altitude, statusBody(...).
#include <QString>
#include <QtMath>
#include <cmath>

namespace AprsFormat {

// "4903.50N" / "4903.50S"
inline QString latString(double lat)
{
    const QChar hemi = lat >= 0.0 ? 'N' : 'S';
    lat = std::fabs(lat);
    int deg = int(lat);
    int cent = qRound((lat - deg) * 6000.0);          // hundredths of arc minutes
    if (cent >= 6000) { cent -= 6000; ++deg; }
    return QString("%1%2.%3%4")
        .arg(deg, 2, 10, QChar('0'))
        .arg(cent / 100, 2, 10, QChar('0'))
        .arg(cent % 100, 2, 10, QChar('0'))
        .arg(hemi);
}

// "07201.75W" / "07201.75E"
inline QString lonString(double lon)
{
    const QChar hemi = lon >= 0.0 ? 'E' : 'W';
    lon = std::fabs(lon);
    int deg = int(lon);
    int cent = qRound((lon - deg) * 6000.0);
    if (cent >= 6000) { cent -= 6000; ++deg; }
    return QString("%1%2.%3%4")
        .arg(deg, 3, 10, QChar('0'))
        .arg(cent / 100, 2, 10, QChar('0'))
        .arg(cent % 100, 2, 10, QChar('0'))
        .arg(hemi);
}

// "=4903.50N/07201.75W>..." — course (normalized to 1..360) and speed in knots
// (km/h ÷ 1.852, max. 999) plus altitude "/A=" in feet (×3.28084) optional, then comment
inline QString positionBody(double lat, double lon, QChar symTable, QChar symCode,
                            double courseDeg = -1.0, double speedKmh = -1.0,
                            double altM = -1.0, const QString &comment = QString())
{
    QString body = '=' + latString(lat) + symTable + lonString(lon) + symCode;
    if (courseDeg >= 0.0 && speedKmh >= 0.0) {
        double c = std::fmod(courseDeg, 360.0);
        if (c < 1.0) c = 360.0;
        const int kn = qBound(0, qRound(speedKmh / 1.852), 999);
        body += '/' + QString::number(qRound(c)).rightJustified(3, '0')
                + QString::number(kn).rightJustified(3, '0');
    }
    if (altM >= 0.0)
        body += "/A=" + QString::number(qRound(altM * 3.28084)).rightJustified(6, '0');
    body += comment;
    return body;
}

// ">73!" — status body
inline QString statusBody(const QString &text)
{
    return '>' + text;
}

} // namespace AprsFormat