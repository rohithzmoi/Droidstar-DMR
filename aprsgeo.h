#pragma once
// Geo helpers for APRS (port of Geo.kt: haversine, distanceKm, latLonToLocator)
#include <QString>
#include <QtMath>
#include <cmath>
#include <algorithm>

namespace AprsGeo {

// Haversine in km, Earth radius 6371 km as in the original
inline double haversineKm(double lat1, double lon1, double lat2, double lon2)
{
    constexpr double R = 6371.0;
    const double dLat = qDegreesToRadians(lat2 - lat1);
    const double dLon = qDegreesToRadians(lon2 - lon1);
    const double a = std::sin(dLat / 2.0) * std::sin(dLat / 2.0)
                     + std::cos(qDegreesToRadians(lat1)) * std::cos(qDegreesToRadians(lat2))
                           * std::sin(dLon / 2.0) * std::sin(dLon / 2.0);
    return 2.0 * R * std::asin(std::min(1.0, std::sqrt(a)));
}

// 0/0 counts as "no position" (as distanceKm() in Geo.kt, tolerance 1e-4)
inline bool hasPosition(double lat, double lon)
{
    return !(std::fabs(lat) < 1e-4 && std::fabs(lon) < 1e-4);
}

// Bearing from point 1 to point 2 in degrees (0..360)
inline double bearingDeg(double lat1, double lon1, double lat2, double lon2)
{
    const double p1 = qDegreesToRadians(lat1), p2 = qDegreesToRadians(lat2);
    const double dl = qDegreesToRadians(lon2 - lon1);
    const double y = std::sin(dl) * std::cos(p2);
    const double x = std::cos(p1) * std::sin(p2) - std::sin(p1) * std::cos(p2) * std::cos(dl);
    double b = qRadiansToDegrees(std::atan2(y, x));
    if (b < 0.0) b += 360.0;
    return b;
}

// 8-ray compass direction (N, NE, E, ...)
inline QString compass(double bearing)
{
    static const char *dirs[8] = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" };
    return QString::fromLatin1(dirs[static_cast<int>(std::lround(bearing / 45.0)) % 8]);
}

// 6-character Maidenhead locator from coordinates (as latLonToLocator() in Geo.kt)
inline QString latLonToLocator(double lat, double lon)
{
    double x = qBound(-180.0, lon, 180.0) + 180.0;
    double y = qBound(-90.0, lat, 90.0) + 90.0;
    const int fLon = static_cast<int>(x / 20.0);  x -= fLon * 20.0;
    const int fLat = static_cast<int>(y / 10.0);  y -= fLat * 10.0;
    const int sLon = static_cast<int>(x / 2.0);   x -= sLon * 2.0;
    const int sLat = static_cast<int>(y / 1.0);   y -= sLat * 1.0;
    const int subLon = static_cast<int>(x / (2.0 / 24.0));
    const int subLat = static_cast<int>(y / (1.0 / 24.0));
    QString loc;
    loc += QChar(ushort('A' + fLon));
    loc += QChar(ushort('A' + fLat));
    loc += QString::number(sLon);
    loc += QString::number(sLat);
    loc += QChar(ushort('a' + subLon));
    loc += QChar(ushort('a' + subLat));
    return loc;
}

} // namespace AprsGeo