#include "modeconfig.h"

#include <QSettings>

static const char *kOrderKey = "ui2026/modes_order";
static const char *kEnabledKey = "ui2026/modes_enabled";

ModeConfig::ModeConfig(QObject *parent) : QObject(parent)
{
    load();
}

QStringList ModeConfig::defaultOrder()
{
    return { "REF", "DCS", "XRF", "YSF", "FCS", "DMR", "P25", "NXDN", "M17", "IAX", "FMF", "ECHOLINK" };
}

void ModeConfig::load()
{
    const QStringList all = defaultOrder();
    QSettings s;
    const QStringList storedOrder = s.value(kOrderKey).toStringList();
    const bool hasEnabled = s.contains(kEnabledKey);
    const QStringList storedEnabled = s.value(kEnabledKey).toStringList();

    // Nur bekannte Modi uebernehmen, fehlende (z. B. neue Modi) hinten anhaengen
    m_order.clear();
    for (const QString &m : storedOrder)
        if (all.contains(m) && !m_order.contains(m)) m_order << m;
    for (const QString &m : all)
        if (!m_order.contains(m)) m_order << m;

    m_enabled.clear();
    if (hasEnabled) {
        for (const QString &m : storedEnabled)
            if (all.contains(m) && !m_enabled.contains(m)) m_enabled << m;
        // Neu hinzugekommene Modi (noch nicht in der gespeicherten Reihenfolge) sichtbar schalten
        if (!storedOrder.isEmpty() && !m_enabled.isEmpty())
            for (const QString &m : all)
                if (!storedOrder.contains(m) && !m_enabled.contains(m)) m_enabled << m;
    }
    if (m_enabled.isEmpty()) m_enabled = all;
}

void ModeConfig::save()
{
    QSettings s;
    s.setValue(kOrderKey, m_order);
    s.setValue(kEnabledKey, m_enabled);
    emit changed();
}

QStringList ModeConfig::visibleModes() const
{
    QStringList out;
    for (const QString &m : m_order)
        if (m_enabled.contains(m)) out << m;
    return out;
}

bool ModeConfig::isEnabled(const QString &mode) const
{
    return m_enabled.contains(mode);
}

bool ModeConfig::setEnabled(const QString &mode, bool on)
{
    if (!m_order.contains(mode)) return false;
    if (on) {
        if (!m_enabled.contains(mode)) m_enabled << mode;
    } else {
        if (m_enabled.contains(mode) && m_enabled.size() <= 1) {
            emit changed();   // UI-Checkbox auf gespeicherten Zustand zuruecksetzen
            return false;
        }
        m_enabled.removeAll(mode);
    }
    save();
    return true;
}

void ModeConfig::move(const QString &mode, int delta)
{
    const int i = m_order.indexOf(mode);
    const int j = i + delta;
    if (i < 0 || j < 0 || j >= m_order.size()) return;
    m_order.move(i, j);
    save();
}

void ModeConfig::moveUp(const QString &mode) { move(mode, -1); }
void ModeConfig::moveDown(const QString &mode) { move(mode, +1); }

void ModeConfig::resetDefaults()
{
    m_order = defaultOrder();
    m_enabled = defaultOrder();
    save();
}

QStringList ModeConfig::modesFor(const QString &currentMode) const
{
    QStringList out;
    for (const QString &m : m_order)
        if (m_enabled.contains(m) || m == currentMode) out << m;
    if (!currentMode.isEmpty() && !out.contains(currentMode))
        out << currentMode;   // unbekannter Modus: trotzdem nie unsichtbar
    return out;
}
