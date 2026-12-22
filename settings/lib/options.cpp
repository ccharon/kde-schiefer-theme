// SPDX-License-Identifier: GPL-2.0-or-later
#include "internal.h"
#include "schieferconfig.h"

#include <KLocalizedString>

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDir>
#include <QFileInfo>
#include <QRegularExpression>

#include <algorithm>
#include <optional>

namespace Schiefer
{

// ---------------------------------------------------------------- Option implementations

static const QString BACKDROP = QStringLiteral("org.kde.schiefer.backdrop");
static const QString APPLETSRC = QStringLiteral("plasma-org.kde.plasma.desktop-appletsrc");

using Read = std::function<QVariant()>;
using Write = std::function<void(Changes &, const QVariant &)>;

static std::pair<Read, Write> mozilla(const QString &app)
{
    return {[=]() {
                // nothing to switch before the application has made a profile
                return mozillaProfiles(app).isEmpty() ? QVariant() : QVariant(mozillaEnabled(app));
            },
            [=](Changes &c, const QVariant &v) {
                mozillaWrite(c, app, v.toBool());
            }};
}

static std::pair<Read, Write> schieferrc(const SchieferConfig::BoolEntry &e, std::optional<Reload> reload)
{
    return {[=]() {
                return QVariant(enabled(e));
            },
            [=](Changes &c, const QVariant &v) {
                writeEntry(SchieferConfig::File, {e.group}, e.key, v.toBool(), true);
                if (reload) {
                    c.reloads.insert(*reload);
                }
            }};
}

static std::pair<Read, Write> schieferrcInt(const SchieferConfig::IntEntry &e)
{
    return {[=]() {
                bool ok = false;
                const int n = readEntry(SchieferConfig::File, {e.group}, e.key).toInt(&ok);
                return QVariant(ok ? SchieferConfig::clamp(e, n) : e.fallback);
            },
            [=](Changes &, const QVariant &v) {
                writeEntry(SchieferConfig::File, {e.group}, e.key, SchieferConfig::clamp(e, v.toInt()), true);
            }};
}

// Notes for the applications whose running profiles got new style sheets.
static void mozillaRestartNotes(Changes &c, const QStringList &restart)
{
    for (const QString &name : restart) {
        c.notes << i18n("Restart %1 to see the change.", name);
    }
}

// Shared by the Qt style (schieferrc entry e) and the GTK theme (option gtkName).
static std::pair<Read, Write> qtGtk(const SchieferConfig::BoolEntry &e, const QString &gtkName)
{
    return {[=]() {
                const bool qt = enabled(e);
                bool gtk = qt;
                try {
                    gtk = gtkState().value(gtkName, e.fallback);
                } catch (const Error &) {
                }
                return qt == gtk ? QVariant(qt) : QVariant();
            },
            [=](Changes &c, const QVariant &v) {
                writeEntry(SchieferConfig::File, {e.group}, e.key, v.toBool(), true);
                c.reloads.insert(Reload::Style);
                try {
                    gtkSet(c, gtkName, v.toBool());
                } catch (const Error &e) {
                    c.notes << i18n("GTK unchanged: %1", e.message);
                }
                mozillaRestartNotes(c, mozillaSync(&c.errors));
            }};
}

static std::pair<Read, Write> mouseAction(const QString &button, const QString &schiefer, const QString &plasma)
{
    const QString key = button + QStringLiteral(";NoModifier");
    return {[=]() {
                const QString v = readEntry(APPLETSRC, {QStringLiteral("ActionPlugins"), QStringLiteral("0")}, key);
                return v.isEmpty() ? QVariant() : QVariant(v == schiefer);
            },
            [=](Changes &c, const QVariant &v) {
                plasmaJs(QStringLiteral("var a = ConfigFile(%1, \"ActionPlugins\");\nvar d = ConfigFile(a, \"0\");\nd.writeEntry(%2, %3);\n")
                             .arg(jsStr(APPLETSRC), jsStr(key), jsStr(v.toBool() ? schiefer : plasma)));
                c.reloads.insert(Reload::Plasma);
            }};
}

static QVariant kickerRead()
{
    QStringList types;
    if (plasmaRunning()) {
        types = plasmaJs(QStringLiteral(
                             "var t = [];\nfor (var i = 0; i < panels().length; i++) {\n"
                             "  var ws = panels()[i].widgets();\n"
                             "  for (var j = 0; j < ws.length; j++) t.push(ws[j].type);\n}\nprint(t.join(\",\"));"), ReadTimeout)
                    .split(QLatin1Char(','));
    } else {
        bool ok = false;
        const QString text = readText(configHome() + QLatin1Char('/') + APPLETSRC, &ok);
        if (!ok) {
            return {};
        }
        static const QRegularExpression re(QStringLiteral(R"(^plugin=(\S+))"), QRegularExpression::MultilineOption);
        auto it = re.globalMatch(text);
        while (it.hasNext()) {
            types << it.next().captured(1);
        }
    }
    if (types.contains(QLatin1String("org.kde.plasma.kicker"))) {
        return true;
    }
    if (types.contains(QLatin1String("org.kde.plasma.kickoff"))) {
        return false;
    }
    return {};
}

static void kickerWrite(Changes &c, const QVariant &v)
{
    const bool on = v.toBool();
    const QString from = on ? QStringLiteral("org.kde.plasma.kickoff") : QStringLiteral("org.kde.plasma.kicker");
    const QString to = on ? QStringLiteral("org.kde.plasma.kicker") : QStringLiteral("org.kde.plasma.kickoff");
    // One output line per replacement: "panel:oldId:newId:AppletOrder"
    const QString out = plasmaJs(QStringLiteral(R"(var keys = ["icon", "useCustomButtonImage", "customButtonImage"], r = [];
for (var pi = 0; pi < panels().length; pi++) {
    var p = panels()[pi];
    var ws = p.widgets();
    for (var i = 0; i < ws.length; i++) {
        var w = ws[i];
        if (w.type !== %1) continue;
        var sc = w.globalShortcut, values = {};
        w.currentConfigGroup = ["General"];
        for (var k = 0; k < keys.length; k++) values[keys[k]] = w.readConfig(keys[k], "");
        p.currentConfigGroup = ["General"];
        var order = String(p.readConfig("AppletOrder", ""));
        var oldId = w.id;
        w.remove();
        var x = p.addWidget(%2);
        x.globalShortcut = sc;
        x.currentConfigGroup = ["General"];
        for (var k = 0; k < keys.length; k++) if (values[keys[k]] !== "") x.writeConfig(keys[k], values[keys[k]]);
        r.push(p.id + ":" + oldId + ":" + x.id + ":" + order);
    }
}
print(r.join("\n"));)")
                                     .arg(jsStr(from), jsStr(to)));
    QList<QStringList> replaced;
    for (const QString &line : out.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
        if (line.count(QLatin1Char(':')) >= 3) {
            const int a = line.indexOf(QLatin1Char(':'));
            const int b = line.indexOf(QLatin1Char(':'), a + 1);
            const int d = line.indexOf(QLatin1Char(':'), b + 1);
            replaced.append({line.left(a), line.mid(a + 1, b - a - 1), line.mid(b + 1, d - b - 1), line.mid(d + 1)});
        }
    }
    if (replaced.isEmpty()) {
        c.notes << i18n("No application launcher found in the panels. The menu type is unchanged.");
        return;
    }
    // Plasma 6 rewrites General/AppletOrder shortly after addWidget (new applet last), so the old
    // position can only be restored afterwards.
    c.later.append([replaced](Changes &) {
        for (const QStringList &r : replaced) {
            QStringList ids = r[3].split(QLatin1Char(';'), Qt::SkipEmptyParts);
            const qsizetype i = ids.indexOf(r[1]);
            if (i < 0) {
                continue;
            }
            ids[i] = r[2];
            plasmaJs(QStringLiteral("var p = panelById(%1);\np.currentConfigGroup = [\"General\"];\np.writeConfig(\"AppletOrder\", %2);\np.reloadConfig();")
                         .arg(r[0], jsStr(ids.join(QLatin1Char(';')))));
        }
    });
}

// noteIfUnused: false when an unused backdrop needs no action
static bool backdropWriteValue(Changes &c, const QString &key, const QString &valueJs, bool noteIfUnused = true)
{
    const QString out = plasmaJs(QStringLiteral(R"(var n = 0;
var ds = desktops();
for (var i = 0; i < ds.length; i++) {
    if (ds[i].wallpaperPlugin !== %1) continue;
    ds[i].currentConfigGroup = ["Wallpaper", %1, "General"];
    ds[i].writeConfig(%2, %3);
    ds[i].reloadConfig();
    n++;
}
print(n);)")
                                     .arg(jsStr(BACKDROP), jsStr(key), valueJs));
    if (out == QLatin1String("0")) {
        if (noteIfUnused) {
            c.notes << i18n("No desktop uses the Schiefer pattern backdrop. Turn on the pattern backdrop first.");
        }
        return false;
    }
    return true;
}

static std::pair<Read, Write> backdrop(const SchieferConfig::BoolEntry &e)
{
    const QString key = e.key;
    const bool fallback = e.fallback;
    return {[=]() -> QVariant {
                if (!plasmaRunning()) {
                    return {};
                }
                const QString out = plasmaJs(QStringLiteral(R"(var r = [];
var ds = desktops();
for (var i = 0; i < ds.length; i++) {
    if (ds[i].wallpaperPlugin !== %1) continue;
    ds[i].currentConfigGroup = ["Wallpaper", %1, "General"];
    r.push(String(ds[i].readConfig(%2, %3)));
}
print(r.join(","));)")
                                                 .arg(jsStr(BACKDROP), jsStr(key), fallback ? QStringLiteral("true") : QStringLiteral("false")), ReadTimeout);
                QSet<bool> values;
                for (const QString &v : out.split(QLatin1Char(','), Qt::SkipEmptyParts)) {
                    values.insert(asBool(v, fallback));
                }
                return values.size() == 1 ? QVariant(*values.begin()) : QVariant();
            },
            [=](Changes &c, const QVariant &v) {
                backdropWriteValue(c, key, v.toBool() ? QStringLiteral("true") : QStringLiteral("false"));
            }};
}

// The plugin cannot read the color scheme itself, so the palette's desktop colors are copied into it. The
// single color (per-desktop off) becomes the first of them.
static bool applyDesktopColors(Changes &c, const QString &path, bool noteIfUnused)
{
    const QStringList colors = desktopColorsOf(path);
    if (colors.isEmpty()) {
        return false;
    }
    if (!backdropWriteValue(c, QStringLiteral("DesktopColors"), jsStr(colors.join(QLatin1Char(','))), noteIfUnused)) {
        return false;
    }
    return backdropWriteValue(c, QStringLiteral("Color"), jsStr(colors.first()), noteIfUnused);
}

static QVariant patternRead()
{
    if (!plasmaRunning()) {
        return {};
    }
    const QString out = plasmaJs(QStringLiteral("var r = []; var ds = desktops();\nfor (var i = 0; i < ds.length; i++) r.push(ds[i].wallpaperPlugin);\nprint(r.join(\",\"));"), ReadTimeout);
    QSet<bool> values;
    for (const QString &v : out.split(QLatin1Char(','), Qt::SkipEmptyParts)) {
        values.insert(v == BACKDROP);
    }
    return values.size() == 1 ? QVariant(*values.begin()) : QVariant();
}

static void patternWrite(Changes &c, const QVariant &v)
{
    const bool on = v.toBool();
    plasmaJs(QStringLiteral("var ds = desktops();\nfor (var i = 0; i < ds.length; i++) ds[i].wallpaperPlugin = %1;")
                 .arg(jsStr(on ? BACKDROP : QStringLiteral("org.kde.image"))));
    if (on) {
        const QString scheme = currentScheme();
        for (const Palette &p : palettes()) {
            if (p.scheme == scheme) {
                applyDesktopColors(c, p.path, true);
            }
        }
    }
}

static QVariant cursorRead()
{
    return readEntry(QStringLiteral("kcminputrc"), {QStringLiteral("Mouse")}, QStringLiteral("cursorTheme"), QStringLiteral("breeze_cursors"))
        == QLatin1String("Schiefer");
}

static void cursorWrite(Changes &c, const QVariant &v)
{
    const QString name = v.toBool() ? QStringLiteral("Schiefer") : QStringLiteral("breeze_cursors");
    QStringList dirs = {QDir::homePath() + QStringLiteral("/.icons"), dataHome() + QStringLiteral("/icons")};
    for (const QString &d : dataDirs()) {
        dirs << d + QStringLiteral("/icons");
    }
    bool installed = false;
    for (const QString &d : dirs) {
        installed = installed || QFileInfo(d + QLatin1Char('/') + name + QStringLiteral("/cursors")).isDir();
    }
    if (!installed) {
        throw Error{i18n("The cursor theme %1 is not installed.", name)};
    }
    if (run(QStringLiteral("plasma-apply-cursortheme"), {name}).ok) {
        return;
    }
    // plasma-apply-cursortheme only searches the standard icon paths.
    writeEntry(QStringLiteral("kcminputrc"), {QStringLiteral("Mouse")}, QStringLiteral("cursorTheme"), name, true);
    c.notes << i18n("Running applications use the new cursor after a restart.");
}

static QVariant animRead()
{
    const QString v = readEntry(QStringLiteral("kdeglobals"), {QStringLiteral("KDE")}, QStringLiteral("AnimationDurationFactor"));
    return v.isEmpty() || v.toDouble() > 0;
}

static void animWrite(Changes &c, const QVariant &v)
{
    writeEntry(QStringLiteral("kdeglobals"), {QStringLiteral("KDE")}, QStringLiteral("AnimationDurationFactor"),
               v.toBool() ? QVariant() : QVariant(QStringLiteral("0")), true);
    c.reloads.insert(Reload::KWin);
}

static void lockWrite(Changes &c, const QVariant &v)
{
    if (v.toBool()) {
        lockBuild(false);
    } else {
        lockRemove(c);
    }
}

// ---------------------------------------------------------------- Registry

static Option make(const QString &id, const QVariant &fallback, const std::pair<Read, Write> &rw, bool needsPlasma = false)
{
    Option o;
    o.id = id;
    o.defaultValue = fallback;
    o.read = rw.first;
    o.write = rw.second;
    o.needsPlasma = needsPlasma;
    return o;
}

static Option make(const QString &id, const QVariant &fallback, const Read &read, const Write &write, bool needsPlasma = false)
{
    return make(id, fallback, std::pair<Read, Write>{read, write}, needsPlasma);
}

const QList<Option> &options()
{
    static const QList<Option> list = [] {
        QList<Option> l;
        using namespace SchieferConfig;
        l << make(QStringLiteral("diamond"), RadioDiamond.fallback, qtGtk(RadioDiamond, QStringLiteral("diamond")));
        l << make(QStringLiteral("thin-bevels"), ThinBevels.fallback, qtGtk(ThinBevels, QStringLiteral("thin")));
        l << make(QStringLiteral("animations"), AnimationsEnabled.fallback, schieferrc(AnimationsEnabled, Reload::Style));
        l << make(QStringLiteral("plasma-animations"), true, animRead, animWrite);
        l << make(QStringLiteral("double-click-close"), DoubleClickClose.fallback, schieferrc(DoubleClickClose, Reload::KWin));
        l << make(QStringLiteral("corner-grips"), MotifCorners.fallback, schieferrc(MotifCorners, Reload::KWin));
        l << make(
            QStringLiteral("headerbar"),
            true,
            []() -> QVariant {
                try {
                    return gtkState().value(QStringLiteral("headerbar"), true);
                } catch (const Error &) {
                    return {};
                }
            },
            [](Changes &c, const QVariant &v) {
                gtkSet(c, QStringLiteral("headerbar"), v.toBool());
            });
        l << make(
            QStringLiteral("gtk-motif-colors"),
            MotifColors.fallback,
            []() {
                return QVariant(gtkColorsEnabled());
            },
            [](Changes &c, const QVariant &v) {
                writeEntry(SchieferConfig::File, {MotifColors.group}, MotifColors.key, v.toBool(), true);
                QStringList errors;
                const int count = gtkColorsWrite(v.toBool(), &errors);
                c.errors << errors;
                if (count == 0 && errors.isEmpty() && v.toBool()) {
                    c.notes << i18n("There is no colors.css from kde-gtk-config yet. The exact GTK colors are added at the next login.");
                }
            });
        l << make(
            QStringLiteral("mozilla-web-forms"),
            MozillaWebForms.fallback,
            []() {
                return QVariant(enabled(MozillaWebForms));
            },
            [](Changes &c, const QVariant &v) {
                writeEntry(SchieferConfig::File, {MozillaWebForms.group}, MozillaWebForms.key, v.toBool(), true);
                mozillaRestartNotes(c, mozillaSync(&c.errors));
            });
        // "Defaults" leaves them alone: they change other applications
        for (const QString &app : MOZ_APPS) {
            Option o = make(app, false, mozilla(app));
            o.noTarget = true;
            o.noDefault = true;
            l << o;
        }
        l << make(QStringLiteral("desktop-menu"),
                  true,
                  mouseAction(QStringLiteral("RightButton"), QStringLiteral("org.kde.applauncher"), QStringLiteral("org.kde.contextmenu")),
                  true);
        l << make(QStringLiteral("window-list"),
                  true,
                  mouseAction(QStringLiteral("MiddleButton"), QStringLiteral("switchwindow"), QStringLiteral("org.kde.paste")),
                  true);
        l << make(
            QStringLiteral("window-switcher"),
            true,
            []() {
                return QVariant(readEntry(QStringLiteral("kwinrc"), {QStringLiteral("TabBox")}, QStringLiteral("LayoutName")) == QLatin1String("schiefer"));
            },
            [](Changes &c, const QVariant &v) {
                writeEntry(QStringLiteral("kwinrc"),
                           {QStringLiteral("TabBox")},
                           QStringLiteral("LayoutName"),
                           v.toBool() ? QVariant(QStringLiteral("schiefer")) : QVariant(),
                           false);
                c.reloads.insert(Reload::KWin);
            });
        Option kicker = make(QStringLiteral("kicker"), true, kickerRead, kickerWrite, true);
        kicker.noTarget = true;
        l << kicker;
        l << make(QStringLiteral("pattern-backdrop"), true, patternRead, patternWrite, true);
        l << make(QStringLiteral("per-desktop"), Backdrop::PerDesktop.fallback, backdrop(Backdrop::PerDesktop), true);
        l << make(QStringLiteral("crossfade"), Backdrop::Crossfade.fallback, backdrop(Backdrop::Crossfade), true);
        l << make(QStringLiteral("cursor"), true, cursorRead, cursorWrite);
        l << make(QStringLiteral("lockscreen"), true, lockRead, lockWrite);
        // The dock widgets follow the change notification of schieferrc, so no reload is needed.
        l << make(QStringLiteral("frontpanel-color"), FrontPanelColor.fallback, schieferrc(FrontPanelColor, std::nullopt));
        l << make(QStringLiteral("dock-ledge"), Ledge.fallback, schieferrc(Ledge, std::nullopt));
        l << make(QStringLiteral("dock-embossed-labels"), EmbossedLabels.fallback, schieferrc(EmbossedLabels, std::nullopt));
        Option tab = make(QStringLiteral("tab-raise"), TabRaise.fallback, schieferrcInt(TabRaise));
        tab.min = TabRaise.min;
        tab.max = TabRaise.max;
        l << tab;
        return l;
    }();
    return list;
}

const Option *option(const QString &id)
{
    for (const Option &o : options()) {
        if (o.id == id) {
            return &o;
        }
    }
    return nullptr;
}

void applyPalette(Changes &changes, const Palette &palette)
{
    const Proc r = run(QStringLiteral("plasma-apply-colorscheme"), {palette.scheme});
    if (!r.ok) {
        throw Error{i18n("plasma-apply-colorscheme failed: %1", r.err.isEmpty() ? r.out.trimmed() : r.err)};
    }
    if (!plasmaRunning()) {
        changes.notes << i18n("Plasma is not running. The desktop colors were not applied.");
    } else {
        // turning on the pattern backdrop later copies the colors itself
        applyDesktopColors(changes, palette.path, false);
    }
    // The dock reads its colors from the scheme itself. GTK follows through kde-gtk-config, and the
    // kded module appends the exact Motif colors once colors.css is rewritten.
    // kded may have written the new colors already, so the note goes by what runs, not by what this call wrote
    mozillaSync(&changes.errors);
    for (const QString &app : MOZ_APPS) {
        const QStringList profiles = mozillaProfiles(app);
        if (mozillaEnabled(app) && std::any_of(profiles.cbegin(), profiles.cend(), mozillaRunning)) {
            changes.notes << i18n("Restart %1 to see the new colors.", mozillaName(app));
        }
    }
}

// ---------------------------------------------------------------- Finishing an apply run

static void reloadAll(Changes &c)
{
    if (c.reloads.contains(Reload::Style)) {
        QDBusConnection::sessionBus().send(
            QDBusMessage::createSignal(QStringLiteral("/SchieferStyle"), QStringLiteral("org.kde.Schiefer.Style"), QStringLiteral("reparseConfiguration")));
    }
    if (c.reloads.contains(Reload::KWin)) {
        dbusCall(QStringLiteral("org.kde.KWin"), QStringLiteral("/KWin"), QStringLiteral("org.kde.KWin"), QStringLiteral("reconfigure"));
    }
    if (c.reloads.contains(Reload::Plasma) && plasmaRunning()) {
        dbusCall(QStringLiteral("org.kde.plasmashell"), QStringLiteral("/PlasmaShell"), QStringLiteral("org.kde.PlasmaShell"), QStringLiteral("refreshCurrentShell"));
    }
    if (c.reloads.contains(Reload::Gtk)) {
        gtkReload(c);
    }
}

void finish(Changes &changes)
{
    if (!changes.later.isEmpty()) {
        pause(1000);
    }
    for (const auto &step : std::as_const(changes.later)) {
        try {
            step(changes);
        } catch (const Error &e) {
            changes.errors << e.message;
        }
    }
    changes.later.clear();
    reloadAll(changes);
}

}
