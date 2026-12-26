#pragma once
// ────
// aprssymbols.h — complete APRS symbol catalog as used on aprs.fi
// Source: aprs.org symbolsX.txt (master list) and
// hessu/aprs-symbol-index symbols.csv (the aprs.fi symbol set).
// All symbols listed in both tables; reserved/empty codes
// (e.g. /", /D, /J, /Q, \1–\7) are deliberately omitted.
// ────
#include <QString>
#include <QVector>

namespace AprsSymbols {

struct Entry {
    char table;       // '/' = primary table, '\\' = alternate table
    char code;        // symbol character
    const char *name; // display name
};

inline const QVector<Entry> &all()
{
    static const QVector<Entry> v = {
        // ── Primary table (/) ──
        {'/', '[', "Jogger (running/walking)"},
        {'\\', '-', "House (HF)"},
        {'/', 'b', "Bicycle"},
        {'/', '>', "Car"},
        {'/', '<', "Motorcycle"},
        {'/', 'e', "Horse / rider"},
        {'/', 'F', "Tractor (farm vehicle)"},
        {'/', 'R', "RV (motorhome)"},
        {'/', '=', "Train (locomotive)"},
        {'/', 'U', "Bus"},
        {'/', 's', "Motorboat / ship"},
        {'/', 'w', "Water station"},
        {'/', 'H', "Hotel"},
        {'/', 'K', "School"},
        {'/', 'h', "Hospital"},
        {'/', 'Z', "Windows flag"},
        {'/', 'I', "TCP/IP station"},
        {'/', 'L', "PC user"},
        {'/', 'M', "MacApple"},
        {'/', 'l', "Laptop"},
        {'/', '0', "Circle 0"},
        {'/', '1', "Circle 1"},
        {'/', '2', "Circle 2"},
        {'/', '3', "Circle 3"},
        {'/', '4', "Circle 4"},
        {'/', '5', "Circle 5"},
        {'/', '6', "Circle 6"},
        {'/', '7', "Circle 7"},
        {'/', '8', "Circle 8"},
        {'/', '9', "Circle 9"},
        {'/', '$', "Telephone"},
        {'/', 'v', "Van"},
        {'/', 'j', "Jeep"},
        {'/', 'k', "Truck"},
        {'/', 'T', "SSTV"},
        {'/', 'd', "Fire station"},
        {'/', 'f', "Fire truck"},
        {'/', 'g', "Glider"},
        {'/', 'i', "IOTA island"},
        {'/', '!', "Police station"},
        {'/', '#', "Digipeater"},
        {'/', '%', "DX cluster"},
        {'/', '&', "HF gateway"},
        {'/', '\'', "Small aircraft"},
        {'/', '(', "Mobile satellite station"},
        {'/', ')', "Wheelchair"},
        {'/', '*', "Snowmobile"},
        {'/', '+', "Red cross"},
        {'/', ',', "Boy scouts"},
        {'/', '-', "House (QTH)"},
        {'/', '.', "Red X"},
        {'/', '/', "Red dot"},
        {'/', ':', "Fire"},
        {'/', ';', "Campsite (portable)"},
        {'/', '?', "File server"},
        {'/', '@', "Hurricane forecast (point)"},
        {'/', 'A', "Aid station"},
        {'/', 'B', "BBS"},
        {'/', 'C', "Canoe"},
        {'/', 'E', "Eyeball (event)"},
        {'/', 'G', "Grid square (3x3)"},
        {'/', 'N', "NTS station"},
        {'/', 'O', "Balloon"},
        {'/', 'P', "Police car"},
        {'/', 'S', "Space shuttle"},
        {'/', 'V', "ATV (amateur TV)"},
        {'/', 'W', "Weather service site (NWS)"},
        {'/', 'X', "Helicopter"},
        {'/', 'Y', "Sailboat"},
        {'/', '\\', "DF triangle (direction finding)"},
        {'/', ']', "Mailbox / post office"},
        {'/', '^', "Large aircraft"},
        {'/', '_', "Weather station"},
        {'/', '`', "Satellite dish"},
        {'/', 'a', "Ambulance"},
        {'/', 'c', "Incident command post (ICP)"},
        {'/', 'm', "Mic-E repeater"},
        {'/', 'n', "Node (bull's-eye)"},
        {'/', 'o', "Emergency ops center (EOC)"},
        {'/', 'p', "Dog"},
        {'/', 'q', "Grid square (2x2)"},
        {'/', 'r', "Repeater tower"},
        {'/', 't', "Rest area"},
        {'/', 'u', "Semi-trailer truck"},
        {'/', 'x', "xAPRS (Unix)"},
        {'/', 'y', "Yagi antenna"},
        {'/', 'z', "Shelter"},
        // ── Alternate table (\) ──
        {'\\', '!', "EMERGENCY"},
        {'\\', '#', "Digipeater (green)"},
        {'\\', '$', "Bank / ATM"},
        {'\\', '&', "Gateway station"},
        {'\\', '\'', "Crash site"},
        {'\\', '(', "Cloudy"},
        {'\\', ')', "Firenet MEO (MODIS)"},
        {'\\', '*', "Snow"},
        {'\\', '+', "Church"},
        {'\\', ',', "Girl scouts"},
        {'\\', '.', "Ambiguous (question mark)"},
        {'\\', '/', "Waypoint (destination)"},
        {'\\', '0', "Circle: IRLP/EchoLink/WIRES"},
        {'\\', '8', "802.11 WiFi node"},
        {'\\', '9', "Gas station"},
        {'\\', ':', "Hail"},
        {'\\', ';', "Park / picnic area"},
        {'\\', '<', "Weather warning flag"},
        {'\\', '>', "Red car"},
        {'\\', '?', "Info kiosk"},
        {'\\', '@', "Hurricane / tropical storm"},
        {'\\', 'A', "White box"},
        {'\\', 'B', "Blowing snow"},
        {'\\', 'C', "Coast guard"},
        {'\\', 'D', "Drizzle"},
        {'\\', 'E', "Smoke / chimney"},
        {'\\', 'F', "Freezing rain"},
        {'\\', 'G', "Snow shower"},
        {'\\', 'H', "Haze"},
        {'\\', 'I', "Rain shower"},
        {'\\', 'J', "Lightning"},
        {'\\', 'K', "Kenwood HT"},
        {'\\', 'L', "Lighthouse"},
        {'\\', 'N', "Buoy"},
        {'\\', 'O', "Rocket"},
        {'\\', 'P', "Parking lot"},
        {'\\', 'Q', "Earthquake"},
        {'\\', 'R', "Restaurant"},
        {'\\', 'S', "Satellite"},
        {'\\', 'T', "Thunderstorm"},
        {'\\', 'U', "Sunny"},
        {'\\', 'V', "VORTAC (nav aid)"},
        {'\\', 'W', "NWS station"},
        {'\\', 'X', "Pharmacy"},
        {'\\', '[', "Wall cloud"},
        {'\\', '^', "Aircraft (overhead view)"},
        {'\\', '_', "Weather service"},
        {'\\', '`', "Rain"},
        {'\\', 'a', "Red diamond"},
        {'\\', 'b', "Blowing dust / sand"},
        {'\\', 'c', "CD triangle (RACES/SATERN)"},
        {'\\', 'd', "DX spot"},
        {'\\', 'e', "Sleet"},
        {'\\', 'f', "Funnel cloud"},
        {'\\', 'g', "Storm warning (gale flags)"},
        {'\\', 'h', "Ham shop / store"},
        {'\\', 'i', "Black box (POI)"},
        {'\\', 'j', "Construction / work zone"},
        {'\\', 'k', "SUV / ATV"},
        {'\\', 'm', "Sign board (3-digit)"},
        {'\\', 'n', "Red triangle"},
        {'\\', 'o', "Small circle"},
        {'\\', 'p', "Partly cloudy"},
        {'\\', 'r', "Restrooms"},
        {'\\', 's', "Ship / boat"},
        {'\\', 't', "Tornado"},
        {'\\', 'w', "Flood"},
        {'\\', 'y', "Skywarn"},
        {'\\', 'z', "Emergency shelter"},
        {'\\', '{', "Fog"}
    };
    return v;
}

inline QString keyOf(const Entry &e)   { return QString(QLatin1Char(e.table)) + QLatin1Char(e.code); }
inline QString labelOf(const Entry &e) { return QString::fromLatin1(e.name) + "  (" + QLatin1Char(e.table) + QLatin1Char(e.code) + ")"; }

// Official ‘just-mobile-symbols’ list (APRS 1.1, primary table):
// for the automatic interval function — these symbols are considered to be ‘in motion’.
inline bool isMobileCode(char code)
{
    static const QString mobile = QStringLiteral("!'<=>()*0123456789CFOPRSUXY[\\^abefgjkpsuv");
    return mobile.contains(QChar(code));
}

} // namespace AprsSymbols