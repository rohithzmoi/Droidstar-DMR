/*
    Copyright (C) 2026 DroidStar contributors

    This program is free software: you can redistribute it and/or modify
    it under the terms of the GNU General Public License as published by
    the Free Software Foundation, either version 3 of the License, or
    (at your option) any later version.
*/
#ifndef LANGUAGEMANAGER_H
#define LANGUAGEMANAGER_H

#include <QObject>
#include <QString>
#include <QVariantList>
#include <QTranslator>
#include <QPointer>

class QQmlEngine;

// Runtime UI language switching (no restart).
//
// Translations are compiled from translations/droidstar_<code>.ts into .qm files
// and embedded in the binary under :/i18n/ (see TRANSLATIONS in DroidStar.pro).
// setLanguage() swaps the installed QTranslator and calls QQmlEngine::retranslate(),
// which re-evaluates every QML binding that uses qsTr().
//
// Adding a language: add translations/droidstar_<code>.ts to TRANSLATIONS in
// DroidStar.pro and one entry to kLanguages in languagemanager.cpp.
// Languages without an embedded .qm file are never offered in the selector.
class LanguageManager : public QObject
{
    Q_OBJECT
    // Selected language code ("" = follow the system language).
    Q_PROPERTY(QString language READ language WRITE setLanguage NOTIFY languageChanged)
    // Language actually in effect ("en", "de", ...), resolved from the system when language is "".
    Q_PROPERTY(QString effectiveLanguage READ effectiveLanguage NOTIFY languageChanged)
    // [{ code, name, nativeName }] for every language with a usable translation (plus English source).
    Q_PROPERTY(QVariantList availableLanguages READ availableLanguages CONSTANT)

public:
    explicit LanguageManager(QObject *parent = nullptr);

    // Must be called once, before the QML is loaded, so the first frame is already translated.
    void attachEngine(QQmlEngine *engine);
    // Installs the persisted (or system) language. Call before engine.load().
    void loadInitialLanguage();

    QString language() const { return m_language; }
    QString effectiveLanguage() const { return m_effective; }
    QVariantList availableLanguages() const;

    Q_INVOKABLE void setLanguage(const QString &code);

signals:
    void languageChanged();

private:
    bool isAvailable(const QString &code) const;
    QString resolveSystemLanguage() const;
    void apply(const QString &effective);

    QPointer<QQmlEngine> m_engine;
    QTranslator *m_appTranslator = nullptr;
    QTranslator *m_qtTranslator = nullptr;
    QString m_language;   // persisted choice, "" = system
    QString m_effective;  // in use
};

#endif // LANGUAGEMANAGER_H
