#ifndef CALLSIGNLINKS_H
#define CALLSIGNLINKS_H

// Rufzeichen-Links (QRZ.com, HamQTH, eigene Seiten) fuer die Live Activity.
// - Liste persistent in QSettings "ui2026/callsign_links" (JSON)
// - Logos (apple-touch-icon / favicon) werden automatisch geladen und als PNG
//   im AppDataLocation-Cache ("link_icons") abgelegt.
// - URL-Vorlage: {CALL} = bereinigtes Rufzeichen (DL1NGH-AP2 -> DL1NGH, /P bleibt),
//   {BASECALL} = Rufzeichen ohne Portabel-Zusatz (DL1NGH/P -> DL1NGH).
//   Ohne Platzhalter wird nur die Seite geoeffnet und das Rufzeichen in die
//   Zwischenablage kopiert.

#include <QHash>
#include <QObject>
#include <QStringList>
#include <QUrl>
#include <QVariantList>
#include <functional>

class QNetworkAccessManager;
class QNetworkReply;

class CallsignLinks : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList links READ links NOTIFY linksChanged)
    Q_PROPERTY(QVariantList enabledLinks READ enabledLinks NOTIFY linksChanged)
    Q_PROPERTY(QString statusText READ statusText NOTIFY statusTextChanged)

public:
    explicit CallsignLinks(QObject *parent = nullptr);

    QVariantList links() const;
    QVariantList enabledLinks() const;
    QString statusText() const { return m_status; }

    // Liste bearbeiten. Rueckgabe: leerer String = OK, sonst deutsche Fehlermeldung.
    Q_INVOKABLE QString add(const QString &name, const QString &urlTemplate, const QString &iconUrl = QString());
    Q_INVOKABLE QString update(const QString &id, const QString &name, const QString &urlTemplate, const QString &iconUrl);
    Q_INVOKABLE void remove(const QString &id);
    // Rebuilds a tr() status text after a UI language switch (connected in main.cpp).
    Q_INVOKABLE void retranslateStatus();
    Q_INVOKABLE void setEnabled(const QString &id, bool on);
    Q_INVOKABLE void moveUp(const QString &id);
    Q_INVOKABLE void moveDown(const QString &id);
    Q_INVOKABLE void resetDefaults();

    // Logo (erneut) automatisch laden
    Q_INVOKABLE void reloadIcon(const QString &id);
    Q_INVOKABLE void reloadAllIcons();

    // Rufzeichen-Seite oeffnen. Rueckgabe: Meldung fuer die UI ("" = still).
    Q_INVOKABLE QString open(const QString &id, const QString &rawCall);

    Q_INVOKABLE static QString cleanCallsign(const QString &raw);
    Q_INVOKABLE static QString baseCallsign(const QString &call);
    Q_INVOKABLE static bool hasPlaceholder(const QString &urlTemplate);
    Q_INVOKABLE static QString buildUrl(const QString &urlTemplate, const QString &rawCall);
    Q_INVOKABLE static QString normalizeTemplate(const QString &urlTemplate);

    // Kandidaten aus HTML (fuer Tests oeffentlich): absolute URLs, beste zuerst
    static QList<QUrl> iconCandidatesFromHtml(const QByteArray &html, const QUrl &base);

signals:
    void linksChanged();
    void statusTextChanged();
    void iconResult(const QString &id, bool ok, const QString &message);

private:
    struct Link {
        QString id, name, tmpl, iconUrl, iconFile;
        bool enabled = true;
    };
    struct Fetch {               // laufender Logo-Abruf
        QString id;
        QList<QUrl> queue;       // noch zu probierende Bild-URLs
        bool homepageDone = false;
        QUrl homepage;
        int generation = 0;
    };

    void load();
    void save();
    void loadDefaults();
    int indexOf(const QString &id) const;
    void setStatus(const QString &s);                   // fixed text (e.g. fetch result)
    void setStatusTr(std::function<QString()> fn);      // tr() text, rebuilt on language switch
    void applyStatus(const QString &s);
    QVariantMap toMap(const Link &l) const;
    QString iconDir() const;

    void startFetch(int index);
    void fetchNext(const QString &id);
    void finishFetch(const QString &id, bool ok, const QString &message);
    bool storeIcon(const QString &id, const QByteArray &data, QString *error);
    void fetchMissingIcons();

    QList<Link> m_links;
    QHash<QString, Fetch> m_fetches;
    QNetworkAccessManager *m_nam = nullptr;
    QString m_status;
    std::function<QString()> m_statusFn;
    int m_generation = 0;
};

#endif // CALLSIGNLINKS_H
