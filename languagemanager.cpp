/*
    Copyright (C) 2026 DroidStar contributors

    This program is free software: you can redistribute it and/or modify
    it under the terms of the GNU General Public License as published by
    the Free Software Foundation, either version 3 of the License, or
    (at your option) any later version.
*/
#include "languagemanager.h"

#include <QCoreApplication>
#include <QFile>
#include <QLibraryInfo>
#include <QLocale>
#include <QQmlEngine>
#include <QSettings>
#include <QDebug>

namespace {

struct LanguageInfo {
    const char *code;        // ISO 639-1, also the .ts/.qm suffix
    const char *name;        // English name
    const char *nativeName;  // shown in the selector
};

// All 24 official EU languages. Only those with an embedded :/i18n/droidstar_<code>.qm
// (plus the English source language) are offered, so listing a language here is harmless.
const LanguageInfo kLanguages[] = {
    { "en", "English",    "English" },
    { "bg", "Bulgarian",  "Български" },
    { "cs", "Czech",      "Čeština" },
    { "da", "Danish",     "Dansk" },
    { "de", "German",     "Deutsch" },
    { "el", "Greek",      "Ελληνικά" },
    { "es", "Spanish",    "Español" },
    { "et", "Estonian",   "Eesti" },
    { "fi", "Finnish",    "Suomi" },
    { "fr", "French",     "Français" },
    { "ga", "Irish",      "Gaeilge" },
    { "hr", "Croatian",   "Hrvatski" },
    { "hu", "Hungarian",  "Magyar" },
    { "it", "Italian",    "Italiano" },
    { "lt", "Lithuanian", "Lietuvių" },
    { "lv", "Latvian",    "Latviešu" },
    { "mt", "Maltese",    "Malti" },
    { "nl", "Dutch",      "Nederlands" },
    { "pl", "Polish",     "Polski" },
    { "pt", "Portuguese", "Português" },
    { "ro", "Romanian",   "Română" },
    { "sk", "Slovak",     "Slovenčina" },
    { "sl", "Slovenian",  "Slovenščina" },
    { "sv", "Swedish",    "Svenska" },
};

const char kSettingsKey[] = "UI/LANGUAGE";
const char kSourceLanguage[] = "en";

QString qmPath(const QString &code)
{
    return QStringLiteral(":/i18n/droidstar_%1.qm").arg(code);
}

} // namespace

LanguageManager::LanguageManager(QObject *parent)
    : QObject(parent)
{
}

void LanguageManager::attachEngine(QQmlEngine *engine)
{
    m_engine = engine;
}

bool LanguageManager::isAvailable(const QString &code) const
{
    if (code == QLatin1String(kSourceLanguage))
        return true;
    return QFile::exists(qmPath(code));
}

QVariantList LanguageManager::availableLanguages() const
{
    QVariantList out;
    for (const LanguageInfo &l : kLanguages) {
        const QString code = QString::fromLatin1(l.code);
        if (!isAvailable(code))
            continue;
        QVariantMap m;
        m.insert(QStringLiteral("code"), code);
        m.insert(QStringLiteral("name"), QString::fromLatin1(l.name));
        m.insert(QStringLiteral("nativeName"), QString::fromUtf8(l.nativeName));
        out.append(m);
    }
    return out;
}

QString LanguageManager::resolveSystemLanguage() const
{
    // uiLanguages() is ordered by user preference, e.g. ("de-DE", "en-US").
    const QStringList prefs = QLocale::system().uiLanguages();
    for (const QString &p : prefs) {
        const QString code = p.section(QLatin1Char('-'), 0, 0).section(QLatin1Char('_'), 0, 0).toLower();
        if (isAvailable(code))
            return code;
    }
    return QString::fromLatin1(kSourceLanguage);
}

void LanguageManager::loadInitialLanguage()
{
    QSettings s;
    QString code = s.value(QLatin1String(kSettingsKey)).toString();
    if (!code.isEmpty() && !isAvailable(code))
        code.clear();   // stored language no longer shipped -> follow the system
    m_language = code;
    apply(code.isEmpty() ? resolveSystemLanguage() : code);
}

void LanguageManager::setLanguage(const QString &code)
{
    const QString c = code.trimmed().toLower();
    if (!c.isEmpty() && !isAvailable(c)) {
        qWarning() << "[i18n] language not available:" << c;
        return;
    }
    const QString effective = c.isEmpty() ? resolveSystemLanguage() : c;
    const bool selectionChanged = (c != m_language);
    m_language = c;
    {
        QSettings s;
        s.setValue(QLatin1String(kSettingsKey), c);
        s.sync();
    }
    if (effective != m_effective)
        apply(effective);
    else if (selectionChanged)
        emit languageChanged();
}

void LanguageManager::apply(const QString &effective)
{
    if (m_appTranslator) {
        QCoreApplication::removeTranslator(m_appTranslator);
        delete m_appTranslator;
        m_appTranslator = nullptr;
    }
    if (m_qtTranslator) {
        QCoreApplication::removeTranslator(m_qtTranslator);
        delete m_qtTranslator;
        m_qtTranslator = nullptr;
    }

    if (effective != QLatin1String(kSourceLanguage)) {
        auto *app = new QTranslator(this);
        if (app->load(qmPath(effective))) {
            QCoreApplication::installTranslator(app);
            m_appTranslator = app;
        } else {
            qWarning() << "[i18n] could not load" << qmPath(effective);
            delete app;
        }

        // Qt's own strings (standard dialogs, e.g. the desktop file picker). Prefer a copy
        // embedded under :/i18n/, fall back to the Qt installation (desktop builds).
        auto *qt = new QTranslator(this);
        const QString qtName = QStringLiteral("qtbase_%1").arg(effective);
        if (qt->load(qtName, QStringLiteral(":/i18n"))
            || qt->load(qtName, QLibraryInfo::path(QLibraryInfo::TranslationsPath))) {
            QCoreApplication::installTranslator(qt);
            m_qtTranslator = qt;
        } else {
            delete qt;
        }
    }

    m_effective = effective;
    // QLocale::setDefault() is deliberately NOT changed: number/date formats used in
    // logs, ADIF/CSV export and protocols must stay locale-independent.
    if (m_engine) {
        // Qt.uiLanguage in QML + re-evaluation of every qsTr() binding.
        m_engine->setUiLanguage(effective);
        m_engine->retranslate();
    }
    qDebug() << "[i18n] UI language:" << effective << (m_language.isEmpty() ? "(system)" : "");
    emit languageChanged();
}
