// SPDX-License-Identifier: GPL-2.0-or-later
#include "internal.h"
#include "schiefercolors.h"
#include "schieferconfig.h"

#include <KConfig>
#include <KConfigGroup>
#include <KLocalizedString>

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QRegularExpression>

#include <tuple>
#include <unistd.h>

namespace Schiefer
{

// ---------------------------------------------------------------- Firefox and Thunderbird
// userChrome.css cannot read the KDE colors, so each profile gets a copy of <data>/schiefer/mozilla in
// chrome/schiefer/ and schiefer-colors.css with the Motif colors of the current scheme. userChrome.css,
// userContent.css and user.js get marked lines; the user's own lines stay.

static const QByteArray MOZ_MARK = QByteArrayLiteral("/* schiefer-mozilla */");
const QStringList MOZ_APPS = {QStringLiteral("firefox"), QStringLiteral("thunderbird")};

static const SchieferConfig::BoolEntry &mozillaEntry(const QString &app)
{
    return app == QLatin1String("thunderbird") ? SchieferConfig::Thunderbird : SchieferConfig::Firefox;
}

QString mozillaName(const QString &app)
{
    return app == QLatin1String("thunderbird") ? QStringLiteral("Thunderbird") : QStringLiteral("Firefox");
}

QStringList mozillaProfiles(const QString &app)
{
    const QStringList bases = app == QLatin1String("thunderbird")
        ? QStringList{QDir::homePath() + QStringLiteral("/.thunderbird")}
        : QStringList{QDir::homePath() + QStringLiteral("/.mozilla/firefox"), configHome() + QStringLiteral("/mozilla/firefox")};
    QStringList out;
    for (const QString &base : bases) {
        const QString ini = base + QStringLiteral("/profiles.ini");
        if (!QFileInfo::exists(ini)) {
            continue;
        }
        KConfig cfg(ini, KConfig::SimpleConfig);
        for (const QString &name : cfg.groupList()) {
            const KConfigGroup g = cfg.group(name);
            const QString path = g.readEntry("Path", QString());
            if (path.isEmpty()) {
                continue;
            }
            const QString dir = realPath(g.readEntry("IsRelative", 1) ? base + QLatin1Char('/') + path : path);
            if (QFileInfo(dir).isDir() && !out.contains(dir)) {
                out << dir;
            }
        }
    }
    return out;
}

// "lock" points to "<address>:+<pid>" while the application runs; a lock left by a crash counts as closed.
bool mozillaRunning(const QString &profile)
{
    const QByteArray lock = QFile::encodeName(profile + QStringLiteral("/lock"));
    char buf[256];
    const ssize_t n = ::readlink(lock.constData(), buf, sizeof(buf) - 1);
    if (n < 0) {
        return false;
    }
    const QString target = QString::fromLocal8Bit(buf, n);
    bool ok = false;
    const int pid = target.mid(target.lastIndexOf(QLatin1Char('+')) + 1).toInt(&ok);
    return !ok || QFileInfo::exists(QStringLiteral("/proc/%1").arg(pid));
}

static QString mozillaSource()
{
    for (const QString &d : dataDirs()) {
        const QString p = d + QStringLiteral("/schiefer/mozilla");
        if (QFileInfo::exists(p + QStringLiteral("/common/motif.css"))) {
            return p;
        }
    }
    throw Error{i18n("The Firefox and Thunderbird files of Schiefer are not installed.")};
}

static QByteArray stripMarked(const QByteArray &text)
{
    QByteArrayList lines = text.split('\n');
    lines.removeIf([](const QByteArray &l) {
        return l.contains(MOZ_MARK);
    });
    return lines.join('\n');
}

// Writes text without the marked lines, and deletes the file when nothing else is left.
static bool removeMarked(const QString &path)
{
    bool exists = false;
    const QByteArray text = readBytes(path, &exists);
    if (!exists || !text.contains(MOZ_MARK)) {
        return false;
    }
    const QByteArray rest = stripMarked(text);
    if (rest.trimmed().isEmpty()) {
        QFile::remove(path);
        return true;
    }
    return saveBytes(path, rest);
}

// edge width in px, as in the Qt style
static int mozillaEdge()
{
    return enabled(SchieferConfig::ThinBevels) ? 1 : 2;
}

// The CDE color sets 1-8 of the current scheme: [Schiefer] Color1-8, or the KDE roles for other schemes.
static QByteArray mozillaColors()
{
    KConfig globals(QStringLiteral("kdeglobals"), KConfig::FullConfig);
    const QString name = globals.group(QStringLiteral("General")).readEntry("ColorScheme", QString());
    QString path;
    for (const QString &d : QStringList{dataHome()} + dataDirs()) {
        const QString p = d + QStringLiteral("/color-schemes/") + name + QStringLiteral(".colors");
        if (!name.isEmpty() && QFileInfo::exists(p)) {
            path = p;
            break;
        }
    }
    KConfig scheme(path.isEmpty() ? QStringLiteral("kdeglobals") : path, path.isEmpty() ? KConfig::FullConfig : KConfig::SimpleConfig);
    auto role = [&](const QString &group, const char *key, const QColor &fallback) {
        for (KConfig *cfg : {&scheme, &globals}) {
            const QColor c = schemeValue(cfg->group(group).readEntry(key, QString()));
            if (c.isValid()) {
                return c;
            }
        }
        return fallback;
    };
    const QColor window = role(QStringLiteral("Colors:Window"), "BackgroundNormal", QColor(190, 194, 211));
    QColor sets[9] = {{},
                      role(QStringLiteral("WM"), "activeBackground", QColor(96, 114, 158)),
                      role(QStringLiteral("WM"), "inactiveBackground", window),
                      window,
                      role(QStringLiteral("Colors:View"), "BackgroundNormal", QColor(226, 229, 237)),
                      window,
                      role(QStringLiteral("Colors:Button"), "BackgroundNormal", window),
                      window,
                      window};
    for (KConfig *cfg : {&scheme, &globals}) {
        const KConfigGroup g = cfg->group(QStringLiteral("Schiefer"));
        if (g.exists()) {
            for (int n = 1; n <= 8; ++n) {
                const QColor c = schemeValue(g.readEntry(QStringLiteral("Color%1").arg(n), QString()));
                if (c.isValid()) {
                    sets[n] = c;
                }
            }
            break;
        }
    }
    QString out = QStringLiteral("/* Generated by Schiefer from the color scheme %1. Do not edit; Schiefer rewrites it on palette changes. */\n:root {\n")
                      .arg(name.isEmpty() ? QStringLiteral("?") : name);
    for (int n = 1; n <= 8; ++n) {
        const auto m = SchieferColors::motifColors(sets[n]);
        out += QStringLiteral("  --cde-bg-%1: %2;\n").arg(n).arg(sets[n].name());
        out += QStringLiteral("  --cde-fg-%1: %2;\n").arg(n).arg(m.foreground.name());
        out += QStringLiteral("  --cde-ts-%1: %2;\n").arg(n).arg(m.topShadow.name());
        out += QStringLiteral("  --cde-bs-%1: %2;\n").arg(n).arg(m.bottomShadow.name());
        out += QStringLiteral("  --cde-sel-%1: %2;\n").arg(n).arg(m.select.name());
    }
    const QColor highlight = role(QStringLiteral("Colors:Selection"), "BackgroundNormal", sets[1]);
    out += QStringLiteral("  --cde-highlight-bg: %1;\n").arg(highlight.name());
    out += QStringLiteral("  --cde-highlight-fg: %1;\n").arg(role(QStringLiteral("Colors:Selection"), "ForegroundNormal", Qt::white).name());
    // as the Qt style: focus ring and checked radio button
    out += QStringLiteral("  --cde-focus: %1;\n").arg(SchieferColors::focusColor(highlight).name());
    out += QStringLiteral("  --cde-radio: %1;\n").arg(SchieferColors::radioFill(highlight, sets[5]).name());
    out += QStringLiteral("  --m-edge: %1px;\n").arg(mozillaEdge());
    return (out + QStringLiteral("}\n")).toUtf8();
}

static QByteArray mozillaRead(const QString &source, const QString &file)
{
    bool ok = false;
    const QByteArray text = readBytes(source + QLatin1Char('/') + file, &ok);
    if (!ok) {
        throw Error{i18n("cannot read %1", source + QLatin1Char('/') + file)};
    }
    return text;
}

// the user_pref lines of common/prefs.js; the scroll bar width follows the edges as in Motif (11 px
// arrow plus the edge on both sides)
static QByteArrayList mozillaPrefs(const QString &source)
{
    const QString width = QString::number(11 + 2 * mozillaEdge());
    static const QRegularExpression sizeRe(QStringLiteral(R"re(^(user_pref\("widget\.non-native-theme\.(?:gtk\.scrollbar\.thumb-cross-size|scrollbar\.size\.override)",\s*)\d+(\);)$)re"));
    QByteArrayList out;
    for (const QByteArray &line : mozillaRead(source, QStringLiteral("common/prefs.js")).split('\n')) {
        if (line.startsWith("user_pref(")) {
            QString pref = QString::fromUtf8(line.trimmed());
            pref.replace(sizeRe, QStringLiteral("\\1") + width + QStringLiteral("\\2"));
            out << pref.toUtf8();
        }
    }
    return out;
}

static bool mozillaInstalled(const QString &profile)
{
    return QFileInfo::exists(profile + QStringLiteral("/chrome/schiefer/chrome.css"));
}

// "user_pref(\"name\"," of a line in common/prefs.js, or empty
static QByteArray mozillaPrefStart(const QByteArray &pref)
{
    return pref.left(pref.indexOf(',') + 1);
}

static QString mozillaSavedPrefs(const QString &profile)
{
    return profile + QStringLiteral("/schiefer-prefs.js");
}

// Before the first install: the profile's own values of the preferences Schiefer sets, so turning off
// can put them back.
static void mozillaSavePrefs(const QString &profile, const QByteArrayList &prefs)
{
    const QString saved = mozillaSavedPrefs(profile);
    if (QFileInfo::exists(saved) || mozillaInstalled(profile)) {
        return;
    }
    const QByteArrayList lines = readBytes(profile + QStringLiteral("/prefs.js")).split('\n');
    QByteArray own;
    for (const QByteArray &pref : prefs) {
        const QByteArray start = mozillaPrefStart(pref);
        for (const QByteArray &l : lines) {
            if (!start.isEmpty() && l.startsWith(start)) {
                own += l + '\n';
            }
        }
    }
    saveBytes(saved, own);
}

static bool mozillaInstall(const QString &app, const QString &profile, const QString &source, const QByteArray &colors)
{
    mozillaSavePrefs(profile, mozillaPrefs(source));
    const QString chrome = profile + QStringLiteral("/chrome");
    const QString dir = chrome + QStringLiteral("/schiefer");
    if (!QDir().mkpath(dir)) {
        throw Error{i18n("Cannot create %1.", dir)};
    }
    bool changed = false;
    const std::pair<QString, QString> files[] = {
        {QStringLiteral("common/motif.css"), QStringLiteral("motif.css")},
        {QStringLiteral("common/bevels.css"), QStringLiteral("bevels.css")},
        {QStringLiteral("common/pages.css"), QStringLiteral("pages.css")},
        {QStringLiteral("common/scrollbars.css"), QStringLiteral("scrollbars.css")},
        {app + QStringLiteral("/chrome.css"), QStringLiteral("chrome.css")},
        {app + QStringLiteral("/content.css"), QStringLiteral("content.css")},
    };
    for (const auto &[from, to] : files) {
        changed = saveBytes(dir + QLatin1Char('/') + to, mozillaRead(source, from)) || changed;
    }
    // options: the style sheets import these files always; switched off they hold only a comment
    const std::tuple<QString, QString, bool> optional[] = {
        {QStringLiteral("common/diamond.css"), QStringLiteral("diamond.css"), enabled(SchieferConfig::RadioDiamond)},
        {QStringLiteral("common/forms.css"), QStringLiteral("forms.css"), enabled(SchieferConfig::MozillaWebForms)},
    };
    for (const auto &[from, to, on] : optional) {
        const QByteArray text = on ? mozillaRead(source, from) : QByteArrayLiteral("/* off in the Schiefer settings */\n");
        changed = saveBytes(dir + QLatin1Char('/') + to, text) || changed;
    }
    changed = saveBytes(dir + QStringLiteral("/schiefer-colors.css"), colors) || changed;
    // @import must come before any rule, so the line goes on top
    for (const auto &[file, css] : {std::pair{QStringLiteral("userChrome.css"), "chrome.css"},
                                    std::pair{QStringLiteral("userContent.css"), "content.css"}}) {
        const QString path = chrome + QLatin1Char('/') + file;
        const QByteArray text = readBytes(path);
        if (!text.contains(MOZ_MARK)) {
            changed = saveBytes(path, "@import url(\"schiefer/" + QByteArray(css) + "\"); " + MOZ_MARK + '\n' + text) || changed;
        }
    }
    const QString userJs = profile + QStringLiteral("/user.js");
    QByteArray prefs = stripMarked(readBytes(userJs));
    if (!prefs.isEmpty() && !prefs.endsWith('\n')) {
        prefs += '\n';
    }
    for (const QByteArray &line : mozillaPrefs(source)) {
        prefs += line + " // " + MOZ_MARK + '\n';
    }
    return saveBytes(userJs, prefs) || changed;
}

// Firefox and Thunderbird copy user.js into prefs.js and rewrite prefs.js when they exit. Puts back
// the values saved before the first install.
static void mozillaResetPrefs(const QString &profile, const QByteArrayList &prefs)
{
    const QString path = profile + QStringLiteral("/prefs.js");
    const QString savedPath = mozillaSavedPrefs(profile);
    bool exists = false;
    const QByteArray text = readBytes(path, &exists);
    if (!exists) {
        QFile::remove(savedPath);
        return;
    }
    const QByteArrayList saved = readBytes(savedPath).split('\n');
    // the user's own userChrome.css or userContent.css still needs the style sheets preference
    const bool ownCss = QFileInfo::exists(profile + QStringLiteral("/chrome/userChrome.css"))
        || QFileInfo::exists(profile + QStringLiteral("/chrome/userContent.css"));
    QByteArrayList lines = text.split('\n');
    while (!lines.isEmpty() && lines.last().isEmpty()) {
        lines.removeLast();
    }
    for (const QByteArray &pref : prefs) {
        const QByteArray start = mozillaPrefStart(pref);
        if (start.isEmpty() || (ownCss && pref.contains("legacyUserProfileCustomizations"))) {
            continue;
        }
        lines.removeIf([&start](const QByteArray &l) {
            return l.startsWith(start);
        });
        for (const QByteArray &l : saved) {
            if (l.startsWith(start)) {
                lines << l;
            }
        }
    }
    QByteArray out = lines.join('\n');
    if (!out.isEmpty() && !out.endsWith('\n')) {
        out += '\n';
    }
    saveBytes(path, out);
    QFile::remove(savedPath);
}

static QStringList mozillaPending()
{
    return readEntry(SchieferConfig::File, {SchieferConfig::MozillaGroup}, SchieferConfig::MozillaPendingReset).split(QLatin1Char('\n'), Qt::SkipEmptyParts);
}

static void mozillaSetPending(const QStringList &pending)
{
    writeEntry(SchieferConfig::File,
               {SchieferConfig::MozillaGroup},
               SchieferConfig::MozillaPendingReset,
               pending.isEmpty() ? QVariant() : QVariant(pending.join(QLatin1Char('\n'))),
               false);
}

bool mozillaEnabled(const QString &app)
{
    return enabled(mozillaEntry(app));
}

// Takes the Schiefer files and lines out of a profile. The preferences in prefs.js follow once the
// application is closed (pending).
static void mozillaRemove(const QString &profile, const QString &source, QStringList &pending)
{
    QDir(profile + QStringLiteral("/chrome/schiefer")).removeRecursively();
    removeMarked(profile + QStringLiteral("/chrome/userChrome.css"));
    removeMarked(profile + QStringLiteral("/chrome/userContent.css"));
    removeMarked(profile + QStringLiteral("/user.js"));
    QDir().rmdir(profile + QStringLiteral("/chrome"));
    if (mozillaRunning(profile)) {
        if (!pending.contains(profile)) {
            pending << profile;
        }
    } else if (!source.isEmpty()) {
        mozillaResetPrefs(profile, mozillaPrefs(source));
    }
}

static QStringList mozillaSyncProfiles(QStringList *errors)
{
    QStringList restart;
    QString source;
    try {
        source = mozillaSource();
    } catch (const Error &e) {
        // reported once; the pending resets below need the files too
        if (errors && (mozillaEnabled(MOZ_APPS[0]) || mozillaEnabled(MOZ_APPS[1]) || !mozillaPending().isEmpty())) {
            *errors << e.message;
        }
        return restart;
    }
    QByteArray colors;
    QStringList pending = mozillaPending();
    for (const QString &app : MOZ_APPS) {
        const bool on = mozillaEnabled(app);
        for (const QString &profile : mozillaProfiles(app)) {
            try {
                // a sync that read the option before it was turned off may have put the files back
                if (!on) {
                    if (mozillaInstalled(profile)) {
                        mozillaRemove(profile, source, pending);
                    }
                    continue;
                }
                if (colors.isEmpty()) {
                    colors = mozillaColors();
                }
                if (mozillaInstall(app, profile, source, colors) && mozillaRunning(profile) && !restart.contains(mozillaName(app))) {
                    restart << mozillaName(app);
                }
            } catch (const Error &e) {
                if (errors) {
                    *errors << e.message;
                }
            }
        }
    }
    const QStringList before = mozillaPending();
    pending.removeIf([&](const QString &profile) {
        if (mozillaInstalled(profile) || !QFileInfo(profile).isDir()) {
            return true;
        }
        if (mozillaRunning(profile)) {
            return false;
        }
        try {
            mozillaResetPrefs(profile, mozillaPrefs(source));
            return true;
        } catch (const Error &e) {
            if (errors) {
                *errors << e.message;
            }
            return false;
        }
    });
    if (pending != before) {
        mozillaSetPending(pending);
    }
    return restart;
}

// kded calls this too: a failed schieferrc write must end up in errors, never escape
QStringList mozillaSync(QStringList *errors)
{
    try {
        return mozillaSyncProfiles(errors);
    } catch (const Error &e) {
        if (errors) {
            *errors << e.message;
        }
        return {};
    }
}

void mozillaWrite(Changes &c, const QString &app, bool on)
{
    const SchieferConfig::BoolEntry &e = mozillaEntry(app);
    const QString name = mozillaName(app);
    // turning off works without the installed files; only the preferences then stay in prefs.js
    QString source;
    try {
        source = mozillaSource();
    } catch (const Error &) {
        if (on) {
            throw;
        }
    }
    writeEntry(SchieferConfig::File, {e.group}, e.key, on, true);
    const QByteArray colors = on ? mozillaColors() : QByteArray();
    QStringList pending = mozillaPending();
    bool running = false;
    for (const QString &profile : mozillaProfiles(app)) {
        try {
            if (on) {
                mozillaInstall(app, profile, source, colors);
                pending.removeAll(profile);
            } else {
                mozillaRemove(profile, source, pending);
            }
            running = running || mozillaRunning(profile);
        } catch (const Error &err) {
            c.errors << err.message;
        }
    }
    mozillaSetPending(pending);
    if (running) {
        c.notes << (on ? i18n("Restart %1 to see the change.", name)
                       : i18n("Restart %1 to see the change. Its scroll bars keep the Schiefer settings until the next login.", name));
    }
}

}
