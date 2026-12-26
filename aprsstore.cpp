#include "aprsstore.h"
#include "aprsgeo.h"
#include <algorithm>

void AprsStore::upsert(const AprsPacket &p, qint64 nowMs)
{
    AprsStation st = m_stations.value(p.call);
    st.call = p.call;
    st.symTable = p.symTable;
    st.symCode = p.symCode;
    st.lat = p.lat;
    st.lon = p.lon;
    st.lastHeard = nowMs;
    st.raw = p.raw;
    const AprsWx wx = parseWx(p.comment);
    if (wx.valid) {
        st.wx = wx;
        st.cleanComment = p.comment.left(p.comment.indexOf('_')).trimmed();
    } else {
        st.cleanComment = p.comment.trimmed();
    }
    m_stations.insert(p.call, st);
}

void AprsStore::prune(qint64 nowMs, qint64 maxAgeMs)
{
    for (auto it = m_stations.begin(); it != m_stations.end();) {
        if (nowMs - it->lastHeard > maxAgeMs) it = m_stations.erase(it);
        else ++it;
    }
}

QList<AprsNear> AprsStore::nearby(double lat, double lon, int maxCount) const
{
    QList<AprsNear> out;
    if (!AprsGeo::hasPosition(lat, lon)) return out;
    out.reserve(m_stations.size());
    for (const AprsStation &st : m_stations) {
        if (!AprsGeo::hasPosition(st.lat, st.lon)) continue;   // 0/0 = no position
        AprsNear n;
        n.station = st;
        n.distKm = AprsGeo::haversineKm(lat, lon, st.lat, st.lon);
        n.bearingDeg = AprsGeo::bearingDeg(lat, lon, st.lat, st.lon);
        out.append(n);
    }
    std::sort(out.begin(), out.end(), [](const AprsNear &a, const AprsNear &b) {
        return a.distKm < b.distKm;
    });
    while (out.size() > maxCount)
        out.removeLast();                    // max. 200 as in the original
    return out;
}

AprsWx AprsStore::parseWx(const QString &comment)
{
    AprsWx wx;
    const int us = comment.indexOf('_');
    if (us < 0) return wx;
    const QString s = comment.mid(us + 1);
    int i = 0;
    while (i < s.length()) {
        const QChar key = s.at(i);
        if (!key.isLetter()) { ++i; continue; }
        int j = i + 1;
        while (j < s.length() && (s.at(j).isDigit() || s.at(j) == '.')) ++j;
        const QString val = s.mid(i + 1, j - i - 1);
        const double v = val.toDouble();
        switch (key.toLatin1()) {
        case 'c': if (!val.isEmpty()) { wx.windDirDeg  = (val == QLatin1String("...")) ? -1.0 : v; wx.valid = true; } break;
        case 's': if (!val.isEmpty()) { wx.windKmh     = v * 1.852;  wx.valid = true; } break;  // knots -> km/h
        case 'g': if (!val.isEmpty()) { wx.gustKmh     = v * 1.852;  wx.valid = true; } break;
        case 't': if (val.length() >= 3) { wx.tempC    = (v - 32.0) * 5.0 / 9.0; wx.valid = true; } break;  // °F -> °C
        case 'h': if (val.length() >= 2) { wx.humidityPct = (qRound(v) <= 0) ? 100 : qRound(v); wx.valid = true; } break;
        case 'b': if (val.length() >= 5) { wx.pressureHpa = v / 10.0; wx.valid = true; } break;  // tenths of hPa
        case 'r': if (!val.isEmpty()) { wx.rainMm1h    = v * 0.254;  wx.valid = true; } break;  // inches/100 -> mm
        case 'p': if (!val.isEmpty()) { wx.rainMm24h   = v * 0.254;  wx.valid = true; } break;
        case 'P': if (!val.isEmpty()) { wx.rainMmSinceMidnight = v * 0.254; wx.valid = true; } break;
        default: break;
        }
        i = j;
    }
    return wx;
}