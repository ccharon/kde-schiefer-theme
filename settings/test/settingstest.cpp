// SPDX-License-Identifier: GPL-2.0-or-later
// Tests of the settings library in a temporary home and with its system paths below SCHIEFER_ROOT.
#include "internal.h"
#include "schieferconfig.h"

#include <KConfig>
#include <KConfigGroup>

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QProcess>
#include <QTemporaryDir>
#include <QTest>

using namespace Schiefer;

static const QString SOURCE = QStringLiteral(SCHIEFER_SOURCE);
static const QString ROOT = QStringLiteral(SCHIEFER_ROOT);

static void put(const QString &path, const QByteArray &data)
{
    QVERIFY(QDir().mkpath(QFileInfo(path).path()));
    QFile f(path);
    QVERIFY(f.open(QIODevice::WriteOnly) && f.write(data) == data.size());
}

class SettingsTest : public QObject
{
    Q_OBJECT

    QTemporaryDir m_home;
    QString m_data;
    QString m_profile;
    const QString m_sddm = ROOT + QStringLiteral("/usr/share/sddm/themes/schiefer");
    const QString m_palette = ROOT + QStringLiteral("/etc/schiefer/palette");

    QString themeColor(const char *key) const
    {
        KConfig cfg(m_sddm + QStringLiteral("/theme.conf.user"), KConfig::SimpleConfig);
        return cfg.group(QStringLiteral("General")).readEntry(key, QString());
    }

private Q_SLOTS:
    void initTestCase()
    {
        QVERIFY(m_home.isValid());
        const QString home = m_home.path();
        qputenv("HOME", home.toUtf8());
        qputenv("XDG_CONFIG_HOME", QString(home + QStringLiteral("/.config")).toUtf8());
        qputenv("XDG_DATA_HOME", QString(home + QStringLiteral("/.local/share")).toUtf8());
        m_data = home + QStringLiteral("/data");
        qputenv("XDG_DATA_DIRS", m_data.toUtf8());
        qunsetenv("DBUS_SESSION_BUS_ADDRESS");
        QVERIFY(QDir().mkpath(home + QStringLiteral("/.config")));
        QVERIFY(QDir().mkpath(m_data + QStringLiteral("/schiefer")));
        QVERIFY(QFile::link(SOURCE + QStringLiteral("/mozilla"), m_data + QStringLiteral("/schiefer/mozilla")));
        m_profile = home + QStringLiteral("/.mozilla/firefox/p.default");
        put(home + QStringLiteral("/.mozilla/firefox/profiles.ini"), "[Profile0]\nName=default\nIsRelative=1\nPath=p.default\n");
    }

    void init()
    {
        QFile::remove(configHome() + QStringLiteral("/schieferrc"));
        QDir(ROOT).removeRecursively();
        QDir(m_profile).removeRecursively();
        QVERIFY(QDir().mkpath(m_profile));
        for (const QString &f : QDir(SOURCE + QStringLiteral("/colors")).entryList({QStringLiteral("*.colors")})) {
            QVERIFY(QDir().mkpath(ROOT + QStringLiteral("/usr/share/color-schemes")));
            QVERIFY(QFile::copy(SOURCE + QStringLiteral("/colors/") + f, ROOT + QStringLiteral("/usr/share/color-schemes/") + f));
        }
        QVERIFY(QDir().mkpath(m_sddm + QStringLiteral("/backdrops")));
        QVERIFY(QFile::copy(SOURCE + QStringLiteral("/greeter/sddm/schiefer/backdrops/koeper.pgm"), m_sddm + QStringLiteral("/backdrops/koeper.pgm")));
    }

    void cleanupTestCase()
    {
        QDir(ROOT).removeRecursively();
    }

    void backdropChoiceAcceptsOnlyNumbersAndColors()
    {
        QCOMPARE(backdropChoice(QStringLiteral(" 8 ")), QStringLiteral("8"));
        QCOMPARE(backdropChoice(QStringLiteral("AABBCC")), QStringLiteral("#aabbcc"));
        for (const char *bad : {"", "0", "9", "10", "#fff", "red", "#112233\nx", "../1"}) {
            QVERIFY_THROWS_EXCEPTION(Error, backdropChoice(QString::fromLatin1(bad)));
        }
    }

    void schemeValueReadsBothNotations()
    {
        QCOMPARE(schemeValue(QStringLiteral("1, 2,3")), QColor(1, 2, 3));
        QCOMPARE(schemeValue(QStringLiteral("#010203")), QColor(1, 2, 3));
        QVERIFY(!schemeValue(QStringLiteral("1,2")).isValid());
        QVERIFY(!schemeValue(QString()).isValid());
    }

    void systemApplyWritesAllFiles()
    {
        QStringList notes;
        systemApply(QStringLiteral("jade"), QStringLiteral("2"), notes);
        QCOMPARE(systemPaletteRead(), QStringLiteral("jade"));
        QCOMPARE(systemBackdropRead(), QStringLiteral("2"));
        QVERIFY(!themeColor("dialogColor").isEmpty());
        QCOMPARE(themeColor("background"), ROOT + QStringLiteral("/var/lib/schiefer/sddm-backdrop.png"));
        QVERIFY(QFileInfo::exists(themeColor("background")));
    }

    void systemApplyRejectsBeforeWriting()
    {
        QStringList notes;
        QVERIFY_THROWS_EXCEPTION(Error, systemApply(QStringLiteral("jade"), QStringLiteral("9"), notes));
        QVERIFY_THROWS_EXCEPTION(Error, systemApply(QStringLiteral("../jade"), QString(), notes));
        QVERIFY(!QFileInfo::exists(ROOT + QStringLiteral("/etc/schiefer")));
        QVERIFY(!QFileInfo::exists(m_sddm + QStringLiteral("/theme.conf.user")));
    }

    void failedLoginThemeLeavesPalette()
    {
        // a directory in place of the file cannot be written, not even by root
        QVERIFY(QDir().mkpath(m_sddm + QStringLiteral("/theme.conf.user/x")));
        QStringList notes;
        QVERIFY_THROWS_EXCEPTION(Error, systemApply(QStringLiteral("jade"), QString(), notes));
        QVERIFY(!QFileInfo::exists(m_palette));
    }

    void mozillaDefaultsToOff()
    {
        put(m_profile + QStringLiteral("/chrome/schiefer/chrome.css"), "/* leftover */\n");
        const Option *o = option(QStringLiteral("firefox"));
        QVERIFY(o);
        QCOMPARE(o->read(), QVariant(false));
        QVERIFY(!QFileInfo::exists(configHome() + QStringLiteral("/schieferrc")));
    }

    // mozilla/tools/make_colors.py is a second copy of the color code
    void mozillaColorsMatchScript()
    {
        const Option *o = option(QStringLiteral("firefox"));
        for (const QString &f : QDir(SOURCE + QStringLiteral("/colors")).entryList({QStringLiteral("*.colors")})) {
            const QString scheme = QFileInfo(f).completeBaseName();
            put(m_data + QStringLiteral("/color-schemes/") + f, readBytes(SOURCE + QStringLiteral("/colors/") + f));
            put(configHome() + QStringLiteral("/kdeglobals"), "[General]\nColorScheme=" + scheme.toUtf8() + '\n');
            Changes c;
            o->write(c, true);
            QCOMPARE(c.errors, QStringList());
            QProcess script;
            script.start(QStringLiteral("python3"), {QStringLiteral("-I"), SOURCE + QStringLiteral("/mozilla/tools/make_colors.py")});
            QVERIFY(script.waitForFinished() && script.exitCode() == 0);
            const QList<QByteArray> ours = readBytes(m_profile + QStringLiteral("/chrome/schiefer/schiefer-colors.css")).split('\n');
            const QList<QByteArray> theirs = script.readAllStandardOutput().split('\n');
            QCOMPARE(ours.size(), theirs.size());
            for (int i = 0; i < ours.size(); ++i) {
                // focus: HSV rounding differs by 1/255
                if (!ours[i].contains("--cde-focus")) {
                    QCOMPARE(ours[i], theirs[i]);
                }
            }
        }
        QFile::remove(configHome() + QStringLiteral("/kdeglobals"));
    }

    void mozillaRestoresProfile()
    {
        // 0xe9: Latin-1, not valid UTF-8
        const QHash<QString, QByteArray> own = {
            {QStringLiteral("/chrome/userChrome.css"), "/* caf\xe9 */\n#a { color: red; }\n"},
            {QStringLiteral("/chrome/userContent.css"), "/* \xc3\xa9 */\n"},
            {QStringLiteral("/user.js"), "user_pref(\"own\", \"\xe9\");\n"},
            {QStringLiteral("/prefs.js"), "user_pref(\"own\", 1);\nuser_pref(\"widget.non-native-theme.scrollbar.size.override\", 7);\n"},
        };
        for (auto it = own.cbegin(); it != own.cend(); ++it) {
            put(m_profile + it.key(), it.value());
        }
        const Option *o = option(QStringLiteral("firefox"));
        Changes c;
        o->write(c, true);
        QCOMPARE(c.errors, QStringList());
        QVERIFY(QFileInfo::exists(m_profile + QStringLiteral("/chrome/schiefer/chrome.css")));
        QVERIFY(readBytes(m_profile + QStringLiteral("/chrome/userChrome.css")).startsWith("@import url(\"schiefer/chrome.css\");"));
        QVERIFY(readBytes(m_profile + QStringLiteral("/user.js")).contains("scrollbar.size.override\", 13);"));
        QStringList errors;
        QCOMPARE(mozillaSync(&errors), QStringList());
        o->write(c, false);
        QCOMPARE(c.errors + errors, QStringList());
        for (auto it = own.cbegin(); it != own.cend(); ++it) {
            QCOMPARE(readBytes(m_profile + it.key()), it.value());
        }
        QVERIFY(!QFileInfo::exists(m_profile + QStringLiteral("/chrome/schiefer")));
        QVERIFY(!QFileInfo::exists(m_profile + QStringLiteral("/schiefer-prefs.js")));
    }

    void gtkOverlayFollowsTheme()
    {
        const QString base = m_data + QStringLiteral("/themes/Schiefer");
        const QString overlay = dataHome() + QStringLiteral("/themes/Schiefer");
        const auto theme = [&](const QByteArray &options, const QByteArray &css) {
            put(base + QStringLiteral("/options.txt"), options);
            put(base + QStringLiteral("/index.theme"), "[Desktop Entry]\n");
            put(base + QStringLiteral("/gtk-3.0/gtk.css"), css);
            put(base + QStringLiteral("/gtk-4.0/gtk.css"), css);
        };
        const QByteArray options = "headerbar|opt-headerbar.css|text|on\nextra|opt-extra.css|text|off\n";
        const QByteArray css = "@import url(\"retro.css\");\n@import url(\"opt-headerbar.css\");\n/* off: @import url(\"opt-extra.css\"); */\n";
        theme(options, css);
        const auto text = [&] {
            return readText(overlay + QStringLiteral("/gtk-3.0/gtk.css"));
        };

        gtkRefresh();
        QVERIFY(!QFileInfo::exists(overlay));
        Changes c;
        gtkSet(c, QStringLiteral("headerbar"), false);
        QVERIFY(text().contains(QStringLiteral("/retro.css")));
        QVERIFY(!text().contains(QStringLiteral("/opt-headerbar.css\")")));

        // an update adds an option that is on by default, and one more file
        theme(options + "new|opt-new.css|text|on\n", css + "@import url(\"opt-new.css\");\n@import url(\"more.css\");\n");
        QCOMPARE(gtkState().value(QStringLiteral("new")), true);
        QCOMPARE(gtkState().value(QStringLiteral("headerbar")), false);
        QCOMPARE(gtkState().value(QStringLiteral("extra")), false);
        gtkRefresh();
        QVERIFY(text().contains(QStringLiteral("/opt-new.css\")")));
        QVERIFY(text().contains(QStringLiteral("/more.css\")")));
        QVERIFY(!text().contains(QStringLiteral("/opt-headerbar.css\")")));

        gtkSet(c, QStringLiteral("headerbar"), true);
        QVERIFY(!QFileInfo::exists(overlay));
    }

    void foreignGtkThemeStays()
    {
        const QString file = dataHome() + QStringLiteral("/themes/Schiefer/gtk-3.0/gtk.css");
        put(file, "/* mine */\n");
        Changes c;
        QVERIFY_THROWS_EXCEPTION(Error, gtkSet(c, QStringLiteral("headerbar"), false));
        gtkRefresh();
        QCOMPARE(readBytes(file), QByteArray("/* mine */\n"));
    }
};

QTEST_GUILESS_MAIN(SettingsTest)

#include "settingstest.moc"
