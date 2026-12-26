#pragma once
// Station store (port of AprsStore.kt): last position per callsign,
// pruning by age (1 h), nearby list with distance and bearing (max. 200).
#include <QHash>
#include <QList>
#include <QString>
#include "aprsparser.h"

// APRS weather from the position comment (subset of the AprsWeather fields)
struct AprsWx {
    bool valid = false;
    double windDirDeg = -1.0;          // -1 = unknown ("c...")
    double windKmh = -1.0;
    double gustKmh = -1.0;
    double tempC = -999.0;
    int humidityPct = -1;
    double pressureHpa = -1.0;
    double rainMm1h = -1.0;
    double rainMm24h = -1.0;
    double rainMmSinceMidnight = -1.0;
};

struct AprsStation {
    QString call;
    QChar symTable = '/';
    QChar symCode = ' ';
    double lat = 0.0;
    double lon = 0.0;
    qint64 lastHeard = 0;              // ms since epoch
    QString raw;                       // last raw packet
    QString cleanComment;              // comment without the weather part
    AprsWx wx;
};

struct AprsNear {
    AprsStation station;
    double distKm = 0.0;
    double bearingDeg = 0.0;
};

class AprsStore {
public:
    void upsert(const AprsPacket &p, qint64 nowMs);
    void prune(qint64 nowMs, qint64 maxAgeMs = 3600 * 1000);
    QList<AprsNear> nearby(double lat, double lon, int maxCount = 200) const;
    int count() const { return m_stations.size(); }
    void clear() { m_stations.clear(); }

    static AprsWx parseWx(const QString &comment);

private:
    QHash<QString, AprsStation> m_stations;
};