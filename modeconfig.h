// Betriebsarten-Konfiguration: Reihenfolge und Sichtbarkeit der Modi im
// "Select Mode"-Dialog. Persistiert in QSettings (ui2026/modes_order,
// ui2026/modes_enabled).
#ifndef MODECONFIG_H
#define MODECONFIG_H

#include <QObject>
#include <QStringList>

class ModeConfig : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QStringList allModes READ allModes CONSTANT)
    Q_PROPERTY(QStringList order READ order NOTIFY changed)
    Q_PROPERTY(QStringList enabledModes READ enabledModes NOTIFY changed)
    Q_PROPERTY(QStringList visibleModes READ visibleModes NOTIFY changed)

public:
    explicit ModeConfig(QObject *parent = nullptr);

    static QStringList defaultOrder();

    QStringList allModes() const { return defaultOrder(); }
    QStringList order() const { return m_order; }
    QStringList enabledModes() const { return m_enabled; }
    // Reihenfolge gefiltert auf aktivierte Modi
    QStringList visibleModes() const;

    Q_INVOKABLE bool isEnabled(const QString &mode) const;
    // false, wenn der letzte aktive Modus abgeschaltet werden soll
    Q_INVOKABLE bool setEnabled(const QString &mode, bool on);
    Q_INVOKABLE void moveUp(const QString &mode);
    Q_INVOKABLE void moveDown(const QString &mode);
    Q_INVOKABLE void resetDefaults();
    // Sichtbare Modi; der aktuell gewaehlte Modus ist immer enthalten
    // (an seiner Position in der Reihenfolge), auch wenn er abgeschaltet ist.
    Q_INVOKABLE QStringList modesFor(const QString &currentMode) const;

signals:
    void changed();

private:
    void load();
    void save();
    void move(const QString &mode, int delta);

    QStringList m_order;
    QStringList m_enabled;
};

#endif // MODECONFIG_H
