#include "callsignlinks.h"
#include "wavelog.h"

#include <QBuffer>
#include <QClipboard>
#include <QDateTime>
#include <QDesktopServices>
#include <QDir>
#include <QFile>
#include <QGuiApplication>
#include <QImage>
#include <QImageReader>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QRegularExpression>
#include <QSet>
#include <QSettings>
#include <QStandardPaths>
#include <QTimer>
#include <QUuid>
#include <algorithm>

static const char *kSettingsKey = "ui2026/callsign_links";
static const int kTimeoutMs = 10000;
static const qint64 kMaxDownload = 3 * 1024 * 1024;
static const int kIconMaxPx = 96;

CallsignLinks::CallsignLinks(QObject *parent)
    : QObject(parent), m_nam(new QNetworkAccessManager(this))
{
    load();
    // Fehlende Logos (z. B. Standard-Eintraege beim ersten Start) im Hintergrund holen
    QTimer::singleShot(2500, this, &CallsignLinks::fetchMissingIcons);
}

// ---------------------------------------------------------------- Helfer

QString CallsignLinks::cleanCallsign(const QString &raw)
{
    return WavelogClient::cleanCallsign(raw);
}

QString CallsignLinks::baseCallsign(const QString &call)
{
    const QString c = cleanCallsign(call);
    if (!c.contains('/')) return c;
    // Laengsten Teil mit Ziffer nehmen: EA8/DL1NGH/P -> DL1NGH
    QString best;
    for (const QString &p : c.split('/', Qt::SkipEmptyParts)) {
        const bool hasDigit = p.contains(QRegularExpression(QStringLiteral("[0-9]")));
        if (hasDigit && p.size() > best.size()) best = p;
    }
    return best.isEmpty() ? c.section('/', 0, 0) : best;
}

bool CallsignLinks::hasPlaceholder(const QString &t)
{
    return t.contains(QLatin1String("{CALL}"), Qt::CaseInsensitive)
        || t.contains(QLatin1String("{BASECALL}"), Qt::CaseInsensitive);
}

QString CallsignLinks::normalizeTemplate(const QString &urlTemplate)
{
    QString t = urlTemplate.trimmed();
    if (t.isEmpty()) return t;
    if (!t.contains(QLatin1String("://"))) t.prepend(QLatin1String("https://"));
    // Platzhalter vereinheitlichen
    t.replace(QRegularExpression(QStringLiteral("\\{basecall\\}"), QRegularExpression::CaseInsensitiveOption),
              QStringLiteral("{BASECALL}"));
    t.replace(QRegularExpression(QStringLiteral("\\{call\\}"), QRegularExpression::CaseInsensitiveOption),
              QStringLiteral("{CALL}"));
    return t;
}

QString CallsignLinks::buildUrl(const QString &urlTemplate, const QString &rawCall)
{
    const QString t = normalizeTemplate(urlTemplate);
    const QString call = cleanCallsign(rawCall);
    QString out = t;
    out.replace(QLatin1String("{CALL}"), QString::fromLatin1(QUrl::toPercentEncoding(call)));
    out.replace(QLatin1String("{BASECALL}"), QString::fromLatin1(QUrl::toPercentEncoding(baseCallsign(call))));
    return out;
}

static QUrl templateUrl(const QString &tmpl)
{
    QString t = CallsignLinks::normalizeTemplate(tmpl);
    t.replace(QLatin1String("{CALL}"), QLatin1String("DB0AA"));
    t.replace(QLatin1String("{BASECALL}"), QLatin1String("DB0AA"));
    return QUrl(t, QUrl::TolerantMode);
}

static QString validateTemplate(const QString &tmpl)
{
    const QUrl u = templateUrl(tmpl);
    if (tmpl.trimmed().isEmpty()) return QObject::tr("Please enter a URL.");
    if (!u.isValid() || u.host().isEmpty()
        || (u.scheme() != QLatin1String("https") && u.scheme() != QLatin1String("http")))
        return QObject::tr("Invalid URL – example: https://www.qrz.com/db/{CALL}");
    return QString();
}

QList<QUrl> CallsignLinks::iconCandidatesFromHtml(const QByteArray &html, const QUrl &base)
{
    struct Cand { QUrl url; int score; };
    QList<Cand> cands;
    static const QRegularExpression linkRe(QStringLiteral("<link\\b[^>]*>"),
                                           QRegularExpression::CaseInsensitiveOption);
    static const QRegularExpression attrRe(
        QStringLiteral("([a-zA-Z][a-zA-Z0-9_-]*)\\s*=\\s*(?:\"([^\"]*)\"|'([^']*)'|([^\\s>]+))"));
    static const QRegularExpression sizeRe(QStringLiteral("(\\d+)\\s*[xX]\\s*(\\d+)"));

    const QString text = QString::fromUtf8(html.left(512 * 1024));
    auto it = linkRe.globalMatch(text);
    while (it.hasNext()) {
        const QString tag = it.next().captured(0);
        QHash<QString, QString> a;
        auto at = attrRe.globalMatch(tag);
        while (at.hasNext()) {
            const auto m = at.next();
            QString v = m.captured(2);
            if (v.isEmpty()) v = m.captured(3);
            if (v.isEmpty()) v = m.captured(4);
            a.insert(m.captured(1).toLower(), v.trimmed());
        }
        const QString rel = a.value(QStringLiteral("rel")).toLower();
        const QString href = a.value(QStringLiteral("href"));
        const QString type = a.value(QStringLiteral("type")).toLower();
        if (!rel.contains(QLatin1String("icon")) || rel.contains(QLatin1String("mask-icon"))) continue;
        if (href.isEmpty() || href.startsWith(QLatin1String("data:"), Qt::CaseInsensitive)) continue;
        if (type.contains(QLatin1String("svg")) || href.toLower().split('?').first().endsWith(QLatin1String(".svg")))
            continue;   // SVG kann ohne QtSvg-Plugin nicht geladen werden

        int score = rel.contains(QLatin1String("apple-touch-icon")) ? 180 : 32;
        const auto sm = sizeRe.match(a.value(QStringLiteral("sizes")));
        if (sm.hasMatch()) score = sm.captured(1).toInt();
        if (score > 512) score = 100;   // Riesenbilder: eher meiden, aber nutzbar
        const QUrl u = base.resolved(QUrl(href, QUrl::TolerantMode));
        if (u.isValid() && (u.scheme() == QLatin1String("https") || u.scheme() == QLatin1String("http")))
            cands.append({u, score});
    }
    std::stable_sort(cands.begin(), cands.end(), [](const Cand &x, const Cand &y) { return x.score > y.score; });
    QList<QUrl> out;
    for (const Cand &c : cands) if (!out.contains(c.url)) out.append(c.url);
    return out;
}

// ---------------------------------------------------------------- Persistenz

QString CallsignLinks::iconDir() const
{
    const QString d = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation) + QStringLiteral("/link_icons");
    QDir().mkpath(d);
    return d;
}

void CallsignLinks::loadDefaults()
{
    m_links.clear();
    Link q; q.id = QStringLiteral("qrz");    q.name = QStringLiteral("QRZ.com"); q.tmpl = QStringLiteral("https://www.qrz.com/db/{CALL}");
    Link h; h.id = QStringLiteral("hamqth"); h.name = QStringLiteral("HamQTH");  h.tmpl = QStringLiteral("https://www.hamqth.com/{CALL}");
    m_links << q << h;
}

void CallsignLinks::load()
{
    QSettings s;
    const QByteArray raw = s.value(kSettingsKey).toString().toUtf8();
    const QJsonDocument doc = QJsonDocument::fromJson(raw);
    m_links.clear();
    if (doc.isArray()) {
        for (const QJsonValue &v : doc.array()) {
            const QJsonObject o = v.toObject();
            Link l;
            l.id = o.value(QStringLiteral("id")).toString();
            l.name = o.value(QStringLiteral("name")).toString();
            l.tmpl = o.value(QStringLiteral("url")).toString();
            l.iconUrl = o.value(QStringLiteral("iconUrl")).toString();
            l.iconFile = o.value(QStringLiteral("iconFile")).toString();
            l.enabled = o.value(QStringLiteral("enabled")).toBool(true);
            if (l.id.isEmpty() || l.tmpl.isEmpty()) continue;
            if (!l.iconFile.isEmpty() && !QFile::exists(QUrl(l.iconFile).toLocalFile())) l.iconFile.clear();
            m_links.append(l);
        }
    } else {
        loadDefaults();   // erster Start (eine bewusst geleerte Liste ist "[]" und bleibt leer)
    }
}

void CallsignLinks::save()
{
    QJsonArray arr;
    for (const Link &l : m_links) {
        QJsonObject o;
        o.insert(QStringLiteral("id"), l.id);
        o.insert(QStringLiteral("name"), l.name);
        o.insert(QStringLiteral("url"), l.tmpl);
        o.insert(QStringLiteral("iconUrl"), l.iconUrl);
        o.insert(QStringLiteral("iconFile"), l.iconFile);
        o.insert(QStringLiteral("enabled"), l.enabled);
        arr.append(o);
    }
    QSettings s;
    s.setValue(kSettingsKey, QString::fromUtf8(QJsonDocument(arr).toJson(QJsonDocument::Compact)));
}

int CallsignLinks::indexOf(const QString &id) const
{
    for (int i = 0; i < m_links.size(); ++i) if (m_links[i].id == id) return i;
    return -1;
}

void CallsignLinks::setStatusTr(std::function<QString()> fn)
{
    m_statusFn = std::move(fn);
    applyStatus(m_statusFn ? m_statusFn() : QString());
}

void CallsignLinks::retranslateStatus()
{
    // tr() texts are rebuilt after a UI language switch; fetch messages stay as they are.
    if (m_statusFn)
        applyStatus(m_statusFn());
}

void CallsignLinks::setStatus(const QString &s)
{
    m_statusFn = nullptr;
    applyStatus(s);
}

void CallsignLinks::applyStatus(const QString &s)
{
    if (m_status == s) return;
    m_status = s;
    emit statusTextChanged();
}

QVariantMap CallsignLinks::toMap(const Link &l) const
{
    QVariantMap m;
    m.insert(QStringLiteral("id"), l.id);
    m.insert(QStringLiteral("name"), l.name);
    m.insert(QStringLiteral("url"), l.tmpl);
    m.insert(QStringLiteral("iconUrl"), l.iconUrl);
    m.insert(QStringLiteral("iconFile"), l.iconFile);
    m.insert(QStringLiteral("enabled"), l.enabled);
    m.insert(QStringLiteral("hasPlaceholder"), hasPlaceholder(l.tmpl));
    m.insert(QStringLiteral("loading"), m_fetches.contains(l.id));
    m.insert(QStringLiteral("host"), templateUrl(l.tmpl).host());
    return m;
}

QVariantList CallsignLinks::links() const
{
    QVariantList out;
    for (const Link &l : m_links) out.append(toMap(l));
    return out;
}

QVariantList CallsignLinks::enabledLinks() const
{
    QVariantList out;
    for (const Link &l : m_links) if (l.enabled) out.append(toMap(l));
    return out;
}

// ---------------------------------------------------------------- Bearbeiten

QString CallsignLinks::add(const QString &name, const QString &urlTemplate, const QString &iconUrl)
{
    const QString err = validateTemplate(urlTemplate);
    if (!err.isEmpty()) return err;
    Link l;
    l.id = QUuid::createUuid().toString(QUuid::WithoutBraces).left(8);
    l.tmpl = normalizeTemplate(urlTemplate);
    l.name = name.trimmed().isEmpty() ? templateUrl(l.tmpl).host() : name.trimmed();
    l.iconUrl = iconUrl.trimmed();
    m_links.append(l);
    save();
    emit linksChanged();
    { const QString n = l.name; setStatusTr([n] { return tr("\"%1\" added – loading logo …").arg(n); }); }
    startFetch(m_links.size() - 1);
    return QString();
}

QString CallsignLinks::update(const QString &id, const QString &name, const QString &urlTemplate, const QString &iconUrl)
{
    const int i = indexOf(id);
    if (i < 0) return tr("Entry not found.");
    const QString err = validateTemplate(urlTemplate);
    if (!err.isEmpty()) return err;
    Link &l = m_links[i];
    const QString newTmpl = normalizeTemplate(urlTemplate);
    const bool refetch = templateUrl(newTmpl).host() != templateUrl(l.tmpl).host()
                         || iconUrl.trimmed() != l.iconUrl || l.iconFile.isEmpty();
    l.tmpl = newTmpl;
    l.name = name.trimmed().isEmpty() ? templateUrl(l.tmpl).host() : name.trimmed();
    l.iconUrl = iconUrl.trimmed();
    save();
    emit linksChanged();
    { const QString n = l.name; setStatusTr([n] { return tr("\"%1\" saved.").arg(n); }); }
    if (refetch) startFetch(i);
    return QString();
}

void CallsignLinks::remove(const QString &id)
{
    const int i = indexOf(id);
    if (i < 0) return;
    if (!m_links[i].iconFile.isEmpty()) QFile::remove(QUrl(m_links[i].iconFile).toLocalFile());
    const QString name = m_links[i].name;
    m_fetches.remove(id);
    m_links.removeAt(i);
    save();
    emit linksChanged();
    setStatusTr([name] { return tr("\"%1\" deleted.").arg(name); });
}

void CallsignLinks::setEnabled(const QString &id, bool on)
{
    const int i = indexOf(id);
    if (i < 0 || m_links[i].enabled == on) return;
    m_links[i].enabled = on;
    save();
    emit linksChanged();
}

void CallsignLinks::moveUp(const QString &id)
{
    const int i = indexOf(id);
    if (i <= 0) return;
    m_links.swapItemsAt(i, i - 1);
    save();
    emit linksChanged();
}

void CallsignLinks::moveDown(const QString &id)
{
    const int i = indexOf(id);
    if (i < 0 || i >= m_links.size() - 1) return;
    m_links.swapItemsAt(i, i + 1);
    save();
    emit linksChanged();
}

void CallsignLinks::resetDefaults()
{
    // Logos der Standard-Eintraege behalten, eigene Logos loeschen
    QHash<QString, QString> keep;
    for (const Link &l : std::as_const(m_links)) {
        if (l.id == QLatin1String("qrz") || l.id == QLatin1String("hamqth")) keep.insert(l.id, l.iconFile);
        else if (!l.iconFile.isEmpty()) QFile::remove(QUrl(l.iconFile).toLocalFile());
    }
    m_fetches.clear();
    loadDefaults();
    for (Link &l : m_links) l.iconFile = keep.value(l.id);
    save();
    emit linksChanged();
    setStatusTr([] { return tr("Default links restored."); });
    fetchMissingIcons();
}

// ---------------------------------------------------------------- Oeffnen

QString CallsignLinks::open(const QString &id, const QString &rawCall)
{
    const int i = indexOf(id);
    if (i < 0) return tr("Link not found.");
    const Link &l = m_links[i];
    const QString call = cleanCallsign(rawCall);
    const bool ph = hasPlaceholder(l.tmpl);
    if (ph && call.isEmpty()) return tr("No callsign available.");
    const QUrl url(buildUrl(l.tmpl, call), QUrl::TolerantMode);
    if (!url.isValid()) return tr("Invalid URL for \"%1\".").arg(l.name);
    if (!QDesktopServices::openUrl(url)) return tr("Could not open the browser.");
    if (!ph && !call.isEmpty()) {
        if (QClipboard *cb = QGuiApplication::clipboard()) cb->setText(call);
        return tr("%1 opened – callsign %2 copied to clipboard.").arg(l.name, call);
    }
    return QString();
}

// ---------------------------------------------------------------- Logos

void CallsignLinks::fetchMissingIcons()
{
    for (int i = 0; i < m_links.size(); ++i)
        if (m_links[i].iconFile.isEmpty() && !m_fetches.contains(m_links[i].id)) startFetch(i);
}

void CallsignLinks::reloadIcon(const QString &id)
{
    const int i = indexOf(id);
    if (i < 0) return;
    { const QString n = m_links[i].name; setStatusTr([n] { return tr("Loading logo for \"%1\" …").arg(n); }); }
    startFetch(i);
}

void CallsignLinks::reloadAllIcons()
{
    for (int i = 0; i < m_links.size(); ++i) startFetch(i);
}

void CallsignLinks::startFetch(int index)
{
    if (index < 0 || index >= m_links.size()) return;
    const Link &l = m_links[index];
    Fetch f;
    f.id = l.id;
    f.generation = ++m_generation;
    const QUrl t = templateUrl(l.tmpl);
    f.homepage.setScheme(t.scheme());
    f.homepage.setHost(t.host());
    if (t.port() > 0) f.homepage.setPort(t.port());
    f.homepage.setPath(QStringLiteral("/"));
    if (!l.iconUrl.isEmpty()) {
        const QUrl own = QUrl::fromUserInput(l.iconUrl);
        if (own.isValid()) f.queue.append(own);
    }
    m_fetches.insert(l.id, f);
    emit linksChanged();
    fetchNext(l.id);
}

static QNetworkRequest makeRequest(const QUrl &url)
{
    QNetworkRequest req(url);
    req.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::NoLessSafeRedirectPolicy);
    req.setMaximumRedirectsAllowed(8);
    req.setTransferTimeout(kTimeoutMs);
    req.setHeader(QNetworkRequest::UserAgentHeader,
                  QStringLiteral("Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) "
                                 "Chrome/124.0 Mobile Safari/537.36 DroidStar"));
    return req;
}

void CallsignLinks::fetchNext(const QString &id)
{
    if (!m_fetches.contains(id)) return;
    Fetch &f = m_fetches[id];
    const int gen = f.generation;

    if (!f.queue.isEmpty()) {
        const QUrl url = f.queue.takeFirst();
        QNetworkRequest req = makeRequest(url);
        req.setRawHeader("Accept", "image/png,image/x-icon,image/*;q=0.9,*/*;q=0.5");
        QNetworkReply *r = m_nam->get(req);
        connect(r, &QNetworkReply::downloadProgress, r, [r](qint64 rec, qint64) { if (rec > kMaxDownload) r->abort(); });
        connect(r, &QNetworkReply::finished, this, [this, r, id, gen]() {
            r->deleteLater();
            if (!m_fetches.contains(id) || m_fetches[id].generation != gen) return;
            QString err;
            if (r->error() == QNetworkReply::NoError && storeIcon(id, r->readAll(), &err)) {
                finishFetch(id, true, tr("Logo loaded (%1).").arg(r->url().host()));
                return;
            }
            fetchNext(id);
        });
        return;
    }

    if (!f.homepageDone) {
        f.homepageDone = true;
        QNetworkRequest req = makeRequest(f.homepage);
        req.setRawHeader("Accept", "text/html,application/xhtml+xml;q=0.9,*/*;q=0.5");
        QNetworkReply *r = m_nam->get(req);
        connect(r, &QNetworkReply::downloadProgress, r, [r](qint64 rec, qint64) { if (rec > kMaxDownload) r->abort(); });
        connect(r, &QNetworkReply::finished, this, [this, r, id, gen]() {
            r->deleteLater();
            if (!m_fetches.contains(id) || m_fetches[id].generation != gen) return;
            Fetch &ff = m_fetches[id];
            QList<QUrl> c;
            QUrl base = ff.homepage;
            if (r->error() == QNetworkReply::NoError) {
                base = r->url();   // nach Redirects
                c = iconCandidatesFromHtml(r->readAll(), base);
            }
            QUrl root = base; root.setPath(QStringLiteral("/")); root.setQuery(QString()); root.setFragment(QString());
            c.append(root.resolved(QUrl(QStringLiteral("/apple-touch-icon.png"))));
            c.append(root.resolved(QUrl(QStringLiteral("/favicon.ico"))));
            // letzter Fallback: Favicon-Dienst (siehe Datenschutzhinweis in der Anleitung)
            c.append(QUrl((QStringLiteral("https://%1/s2/favicons?domain=%2&sz=64").arg(QStringLiteral("www.google.com")))
                              .arg(QString::fromLatin1(QUrl::toPercentEncoding(base.host())))));
            for (const QUrl &u : c) if (!ff.queue.contains(u)) ff.queue.append(u);
            fetchNext(id);
        });
        return;
    }

    finishFetch(id, false, tr("No logo found – showing the first letter instead."));
}

bool CallsignLinks::storeIcon(const QString &id, const QByteArray &data, QString *error)
{
    const int i = indexOf(id);
    if (i < 0 || data.isEmpty()) return false;
    QBuffer buf;
    buf.setData(data);
    buf.open(QIODevice::ReadOnly);
    QImageReader reader(&buf);
    reader.setDecideFormatFromContent(true);
    // Bei .ico mit mehreren Groessen das groesste Bild nehmen
    QImage best;
    const int count = qMax(1, reader.imageCount());
    for (int n = 0; n < count && n < 16; ++n) {
        if (n > 0 && !reader.jumpToImage(n)) break;
        const QImage img = reader.read();
        if (!img.isNull() && img.width() * img.height() > best.width() * best.height()) best = img;
    }
    if (best.isNull() || best.width() < 8 || best.height() < 8) {
        if (error) *error = reader.errorString();
        return false;
    }
    if (best.width() > kIconMaxPx || best.height() > kIconMaxPx)
        best = best.scaled(kIconMaxPx, kIconMaxPx, Qt::KeepAspectRatio, Qt::SmoothTransformation);

    // Neuer Dateiname je Abruf, damit QML nicht das alte Bild aus dem Cache zeigt
    const QString path = iconDir() + QStringLiteral("/%1_%2.png").arg(id).arg(QDateTime::currentMSecsSinceEpoch());
    if (!best.save(path, "PNG")) {
        if (error) *error = tr("Could not save the logo.");
        return false;
    }
    Link &l = m_links[i];
    if (!l.iconFile.isEmpty()) QFile::remove(QUrl(l.iconFile).toLocalFile());
    l.iconFile = QUrl::fromLocalFile(path).toString();
    save();
    return true;
}

void CallsignLinks::finishFetch(const QString &id, bool ok, const QString &message)
{
    m_fetches.remove(id);
    emit linksChanged();
    const int i = indexOf(id);
    const QString name = i >= 0 ? m_links[i].name : id;
    setStatus(QStringLiteral("%1: %2").arg(name, message));
    emit iconResult(id, ok, message);
}
