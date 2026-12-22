// SPDX-License-Identifier: GPL-2.0-or-later
#include "internal.h"
#include "schiefercolors.h"

#include <KConfig>
#include <KConfigGroup>
#include <KLocalizedString>

#include <QBuffer>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QImage>
#include <QRegularExpression>
#include <QSaveFile>

#include <algorithm>

namespace Schiefer
{

QStringList desktopColorsOf(const QString &path)
{
    KConfig cfg(path, KConfig::SimpleConfig);
    QStringList out;
    for (const QString &c : cfg.group(QStringLiteral("Schiefer")).readEntry("DesktopColors", QString()).split(QLatin1Char(','))) {
        if (!c.trimmed().isEmpty()) {
            out << c.trimmed();
        }
    }
    return out;
}

QColor schemeValue(const QString &v)
{
    const QString s = v.trimmed();
    if (s.startsWith(QLatin1Char('#'))) {
        return QColor(s);
    }
    const QStringList c = s.split(QLatin1Char(','));
    return c.size() >= 3 ? QColor(c[0].trimmed().toInt(), c[1].trimmed().toInt(), c[2].trimmed().toInt()) : QColor();
}

// ---------------------------------------------------------------- Palettes

static QColor schemeColor(KConfig &cfg, const QString &group, const QString &key)
{
    return schemeValue(cfg.group(group).readEntry(key, QString()));
}

QList<Palette> palettes(bool system)
{
    QList<Palette> out;
    QSet<QString> seen;
    // system palettes: the directories the root helper accepts, whatever XDG_DATA_DIRS says
    QStringList dirs = system ? SYSTEM_DATA_DIRS : dataDirs();
    if (!system) {
        dirs.prepend(dataHome());
    }
    for (const QString &d : dirs) {
        const QDir cs(d + QStringLiteral("/color-schemes"));
        for (const QString &fn : cs.entryList({QStringLiteral("Schiefer*.colors")}, QDir::Files, QDir::Name)) {
            Palette p;
            p.scheme = fn.chopped(int(qstrlen(".colors")));
            p.id = p.scheme.mid(8).toLower();
            if (p.id.isEmpty()) {
                p.id = QStringLiteral("schiefer");
            }
            if (seen.contains(p.id)) {
                continue;
            }
            seen.insert(p.id);
            p.path = cs.filePath(fn);
            KConfig cfg(p.path, KConfig::SimpleConfig);
            p.name = cfg.group(QStringLiteral("General")).readEntry("Name", p.scheme);
            for (const QString &c : desktopColorsOf(p.path)) {
                p.desktopColors << QColor(c);
            }
            p.window = schemeColor(cfg, QStringLiteral("Colors:Window"), QStringLiteral("BackgroundNormal"));
            p.windowText = schemeColor(cfg, QStringLiteral("Colors:Window"), QStringLiteral("ForegroundNormal"));
            p.selection = schemeColor(cfg, QStringLiteral("Colors:Selection"), QStringLiteral("BackgroundNormal"));
            p.frontPanel = QColor(cfg.group(QStringLiteral("Schiefer")).readEntry("FrontPanel", QString()));
            out << p;
        }
    }
    // Schiefer first, the others by name
    std::stable_sort(out.begin(), out.end(), [](const Palette &a, const Palette &b) {
        if ((a.id == QLatin1String("schiefer")) != (b.id == QLatin1String("schiefer"))) {
            return a.id == QLatin1String("schiefer");
        }
        return a.id < b.id;
    });
    return out;
}

QString currentScheme()
{
    return readEntry(QStringLiteral("kdeglobals"), {QStringLiteral("General")}, QStringLiteral("ColorScheme"));
}

// ---------------------------------------------------------------- System palette
// One palette for the screens before anyone logs in. SDDM reads it from theme.conf.user in its theme
// directory. Plymouth gets it through schiefer-plymouth-info, which reads SYSTEM_PALETTE at every
// initramfs build.

static const QString SYSTEM_PALETTE = QStringLiteral(SCHIEFER_ROOT "/etc/schiefer/palette");
static const QString SYSTEM_BACKDROP = QStringLiteral(SCHIEFER_ROOT "/etc/schiefer/backdrop");
static const QString SDDM_THEME = QStringLiteral(SCHIEFER_ROOT "/usr/share/sddm/themes/schiefer");
static const QString SDDM_TILE = QStringLiteral(SCHIEFER_ROOT "/var/lib/schiefer/sddm-backdrop.png");
static const QString PLYMOUTH_PALETTES = QStringLiteral(SCHIEFER_ROOT "/usr/share/schiefer/plymouth");

static void writeSystemFile(const QString &path, const QByteArray &data)
{
    QDir().mkpath(QFileInfo(path).path());
    QSaveFile f(path);
    if (!f.open(QIODevice::WriteOnly) || f.write(data) < 0) {
        throw Error{i18n("cannot write %1: %2", path, f.errorString())};
    }
    f.setPermissions(QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ReadGroup | QFileDevice::ReadOther);
    if (!f.commit()) {
        throw Error{i18n("cannot write %1: %2", path, f.errorString())};
    }
}

QString systemPaletteRead()
{
    for (const QString &raw : readText(SYSTEM_PALETTE).split(QLatin1Char('\n'))) {
        const QString line = raw.trimmed();
        if (!line.isEmpty() && !line.startsWith(QLatin1Char('#'))) {
            return line.toLower();
        }
    }
    return QStringLiteral("schiefer");
}

QString backdropChoice(const QString &value)
{
    const QString v = value.trimmed().toLower();
    static const QRegularExpression number(QStringLiteral("^[1-8]$"));
    static const QRegularExpression color(QStringLiteral("^#?[0-9a-f]{6}$"));
    if (number.match(v).hasMatch()) {
        return v;
    }
    if (color.match(v).hasMatch()) {
        return v.startsWith(QLatin1Char('#')) ? v : QLatin1Char('#') + v;
    }
    throw Error{i18n("Login backdrop: 1 to 8 or #rrggbb, not %1", value)};
}

QString systemBackdropRead()
{
    for (const QString &line : readText(SYSTEM_BACKDROP).split(QLatin1Char('\n'))) {
        // A color starts with # as well, so comments are the lines that are no valid choice.
        try {
            return backdropChoice(line);
        } catch (const Error &) {
        }
    }
    return QStringLiteral("1");
}

static QString backdropColor(const QString &choice, const QString &path)
{
    if (choice.startsWith(QLatin1Char('#'))) {
        return choice;
    }
    const QStringList colors = desktopColorsOf(path);
    const int n = choice.toInt();
    if (n < 1 || n > colors.size()) {
        throw Error{i18n("%1 has no desktop color %2", path, choice)};
    }
    return colors.at(n - 1);
}

// Twill tile: the ramp levels of backdrops/koeper.pgm (plain PGM) in the ramp of color.
static QByteArray tilePng(const QString &color)
{
    const QStringList tokens = readText(SDDM_THEME + QStringLiteral("/backdrops/koeper.pgm")).split(QRegularExpression(QStringLiteral("\\s+")), Qt::SkipEmptyParts);
    if (tokens.size() < 4 || tokens[0] != QLatin1String("P2") || tokens[3] != QLatin1String("5")) {
        throw Error{i18n("koeper.pgm is missing or broken")};
    }
    // the tile is a small repeating pattern; the bound keeps w * h far from overflowing
    const int w = tokens[1].toInt();
    const int h = tokens[2].toInt();
    if (w <= 0 || h <= 0 || w > 512 || h > 512 || tokens.size() < 4 + qsizetype(w) * h) {
        throw Error{i18n("koeper.pgm is missing or broken")};
    }
    const auto levels = SchieferColors::ramp(QColor(color));
    QImage img(w, h, QImage::Format_RGB888);
    for (int y = 0; y < h; ++y) {
        for (int x = 0; x < w; ++x) {
            img.setPixelColor(x, y, levels[qBound(0, tokens[4 + y * w + x].toInt(), 5)]);
        }
    }
    QByteArray png;
    QBuffer buf(&png);
    buf.open(QIODevice::WriteOnly);
    if (!img.save(&buf, "PNG")) {
        throw Error{i18n("cannot encode the backdrop tile")};
    }
    return png;
}

static QString hexOf(const QColor &c)
{
    if (!c.isValid()) {
        throw Error{i18n("the color scheme lacks a color")};
    }
    return c.name();
}

struct SddmPlan {
    QList<std::pair<QString, QString>> roles;
    QString color;
};

// Everything theme.conf.user gets, worked out before any system file changes; throws on a broken palette.
static SddmPlan sddmPlan(const Palette &p, const QString &backdrop)
{
    KConfig scheme(p.path, KConfig::SimpleConfig);
    // The roles of the lock screen (greeter/kit/Pal.qml, through Kirigami), as SDDM theme keys.
    const QList<std::pair<QString, QString>> roles = {
        {QStringLiteral("dialogColor"), hexOf(schemeColor(scheme, QStringLiteral("Colors:Window"), QStringLiteral("BackgroundNormal")))},
        {QStringLiteral("textColor"), hexOf(schemeColor(scheme, QStringLiteral("Colors:Window"), QStringLiteral("ForegroundNormal")))},
        {QStringLiteral("fieldColor"), hexOf(schemeColor(scheme, QStringLiteral("Colors:View"), QStringLiteral("BackgroundNormal")))},
        {QStringLiteral("fieldTextColor"), hexOf(schemeColor(scheme, QStringLiteral("Colors:View"), QStringLiteral("ForegroundNormal")))},
        {QStringLiteral("activeColor"), hexOf(schemeColor(scheme, QStringLiteral("Colors:Selection"), QStringLiteral("BackgroundNormal")))},
        {QStringLiteral("activeTextColor"), hexOf(schemeColor(scheme, QStringLiteral("Colors:Selection"), QStringLiteral("ForegroundNormal")))},
        {QStringLiteral("alertColor"), hexOf(schemeColor(scheme, QStringLiteral("Colors:Window"), QStringLiteral("ForegroundNegative")))},
    };
    return {roles, backdropColor(backdrop, p.path)};
}

// The plan into theme.conf.user. Other keys there stay, and so does a background image chosen on the
// SDDM settings page unless replaceImage is set.
static void sddmWrite(const SddmPlan &plan, bool replaceImage, QStringList &notes)
{
    const QString userConf = SDDM_THEME + QStringLiteral("/theme.conf.user");
    const QString &color = plan.color;
    KConfig cfg(userConf, KConfig::SimpleConfig);
    KConfigGroup g = cfg.group(QStringLiteral("General"));
    for (const auto &[key, value] : plan.roles) {
        g.writeEntry(key, value);
    }
    g.writeEntry("backgroundColor", color);
    const QString own = g.readEntry("background", QString());
    if (replaceImage || own.isEmpty() || own == SDDM_TILE || own.startsWith(QLatin1String("backdrops/"))) {
        try {
            writeSystemFile(SDDM_TILE, tilePng(color));
            g.writeEntry("background", SDDM_TILE);
        } catch (const Error &e) {
            notes << i18n("No backdrop tile (%1). The login screen shows %2.", e.message, color);
            g.deleteEntry("background");
        }
    }
    if (!cfg.sync()) {
        throw Error{i18n("cannot write %1", userConf)};
    }
    QFile::setPermissions(userConf, QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ReadGroup | QFileDevice::ReadOther);
}

void systemApply(const QString &palette, const QString &backdrop, QStringList &notes)
{
    const QList<Palette> available = palettes(true);
    const auto find = [&](const QString &id) {
        return std::find_if(available.begin(), available.end(), [&](const Palette &p) {
            return p.id == id;
        });
    };
    if (!palette.isEmpty() && find(palette) == available.end()) {
        throw Error{i18n("Unknown palette %1", palette)};
    }
    const QString target = palette.isEmpty() ? systemPaletteRead() : palette;
    const QString choice = backdrop.isEmpty() ? systemBackdropRead() : backdropChoice(backdrop);
    const auto it = find(target);
    const bool sddm = it != available.end() && QFileInfo(SDDM_THEME).isDir();
    // sddmPlan throws before any write if the palette cannot serve the login screen
    const SddmPlan plan = sddm ? sddmPlan(*it, choice) : SddmPlan{};

    // the login screen first: the settings page takes the files in /etc/schiefer for the current state
    if (sddm) {
        sddmWrite(plan, !backdrop.isEmpty(), notes);
    }
    if (!palette.isEmpty()) {
        writeSystemFile(SYSTEM_PALETTE,
                        QStringLiteral("# written by the Schiefer settings; read by the boot screen\n%1\n").arg(palette).toUtf8());
    }
    if (!backdrop.isEmpty()) {
        writeSystemFile(SYSTEM_BACKDROP,
                        QStringLiteral("# written by the Schiefer settings; desktop color 1-8 of the system palette or #rrggbb\n%1\n").arg(choice).toUtf8());
    }
    if (it == available.end()) {
        notes << i18n("The system palette %1 is not installed.", target);
        return;
    }
    if (!sddm) {
        notes << i18n("The Schiefer SDDM theme is not installed.");
        return;
    }
    notes << i18n("The login screen uses the new settings from the next time it starts.");
    if (!palette.isEmpty() && QFileInfo(PLYMOUTH_PALETTES + QLatin1Char('/') + palette).isDir()) {
        notes << i18n("The boot screen uses the new palette after the next initramfs build (dracut, for example with the next kernel).");
    }
}

}
