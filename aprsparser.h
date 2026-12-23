#pragma once
// RX parsing (port of AprsParser.kt): TNC2 line -> position or message.
// As in the original: invalid lines yield type=None, the parser never crashes.
#include <QString>

struct AprsPacket {
    enum Type { None, Position, Message };
    Type type = None;

    QString call;              // sender (uppercase)
    // position
    double lat = 0.0;
    double lon = 0.0;
    QChar symTable = '/';
    QChar symCode = ' ';
    QString comment;
    // message
    QString to;
    QString text;
    QString msgNo;             // empty when there is no number
    bool isAck = false;
    bool isReject = false;

    QString raw;               // raw line (for the RAW display in the station detail)
};

class AprsParser {
public:
    static AprsPacket parse(const QString &line);

private:
    static double dm(const QString &deg, const QString &min, QChar hemi);
    static long base91(const QString &s);
};