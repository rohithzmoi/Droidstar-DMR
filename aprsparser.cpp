#include "aprsparser.h"

// Base-91 (wie base91() im Original): Zeichen - 0x21, jeder Wert 0..90, akkumuliert ×91
long AprsParser::base91(const QString &s)
{
    long v = 0;
    for (int i = 0; i < s.length(); ++i)
        v = v * 91 + (s.at(i).toLatin1() - 33);
    return v;
}

// Grad + Bogenminuten/60, negativ bei S/W (wie dm())
double AprsParser::dm(const QString &deg, const QString &min, QChar hemi)
{
    double d = deg.toDouble() + min.toDouble() / 60.0;
    if (hemi == 'S' || hemi == 'W') d = -d;
    return d;
}

AprsPacket AprsParser::parse(const QString &line)
{
    AprsPacket out;
    const QString s = line.trimmed();
    out.raw = s;

    // Trennung am ersten '>' und ersten ':' danach
    const int gt = s.indexOf('>');
    if (gt <= 0) return out;
    const int colon = s.indexOf(':', gt);
    if (colon < 0) return out;

    out.call = s.left(gt).trimmed().toUpper();
    const QString payload = s.mid(colon + 1);
    if (payload.isEmpty()) return out;
    const QChar c0 = payload.at(0);

    // Nachricht ":ADDRESSEE(9 Zeichen):text" — ack/rej klein -> Ack/Reject mit Nummer
    if (c0 == ':') {
        if (payload.length() < 11) return out;
        out.type = AprsPacket::Message;
        out.to = payload.mid(1, 9).trimmed();
        const QString text = payload.mid(10);
        if (text.startsWith("ack")) {
            out.isAck = true;
            out.msgNo = text.mid(3).trimmed();
        } else if (text.startsWith("rej")) {
            out.isReject = true;
            out.msgNo = text.mid(3).trimmed();
        } else {
            const int brace = text.lastIndexOf('{');
            if (brace >= 0) { out.msgNo = text.mid(brace + 1); out.text = text.left(brace); }
            else out.text = text;
        }
        return out;
    }

    // Position: !/= ohne Timestamp, / bzw. @ mit 8 Zeichen Timestamp (inkl. Formatzeichen)
    if (c0 == '!' || c0 == '=' || c0 == '/' || c0 == '@') {
        const QString body = (c0 == '/' || c0 == '@') ? payload.mid(8) : payload.mid(1);
        if (body.isEmpty()) return out;
        const QChar p0 = body.at(0);

        if (p0.isDigit() || p0 == ' ') {
            // unkomprimiert: lat 8 Zeichen, Symtab 1, lon 9, Symcode 1, Rest Kommentar
            if (body.length() < 19) return out;
            out.lat = dm(body.mid(0, 2), body.mid(2, 5), body.at(7));
            out.symTable = body.at(8);
            out.lon = dm(body.mid(9, 3), body.mid(12, 5), body.at(17));
            out.symCode = body.at(18);
            out.comment = body.mid(19).trimmed();
        } else {
            // komprimiert (Base-91): Symtab 1, lat 4, lon 4, Symcode 1, 2 Bytes Typ, Rest Kommentar
            if (body.length() < 12) return out;
            const double la = 90.0 - base91(body.mid(1, 4)) / 380926.0;
            const double lo = -180.0 + base91(body.mid(5, 4)) / 190463.0;
            if (la < -90.0 || la > 90.0 || lo < -180.0 || lo > 180.0) return out;   // Bereichscheck
            out.lat = la;
            out.lon = lo;
            out.symTable = body.at(0);
            out.symCode = body.at(9);
            out.comment = body.mid(12).trimmed();
        }
        out.type = AprsPacket::Position;
        return out;
    }
    return out;
}