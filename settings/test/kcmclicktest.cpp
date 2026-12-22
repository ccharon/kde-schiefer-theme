/*
 * Clicks every enabled check box on every page of the Schiefer settings module with real mouse
 * events: the first click must enable Apply (needsSave), the second must disable it again
 * unless the box started mixed. The palette box of the login page must show the saved palette.
 * Runs offscreen with an empty XDG_CONFIG_HOME; nothing is saved.
 * Other module: SCHIEFER_KCM=/path/kcm_schiefer.so
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
#include <KPluginMetaData>
#include <KQuickConfigModule>
#include <KQuickConfigModuleLoader>
#include <QGuiApplication>
#include <QMouseEvent>
#include <QQmlEngine>
#include <QQmlPropertyMap>
#include <QQuickItem>
#include <QQuickWindow>
#include <QTemporaryDir>
#include <QTest>
#include <cstdio>

namespace
{
void tap(QQuickWindow &w, QQuickItem *item)
{
    const QPointF p = item->mapToScene({10, item->height() / 2});
    const QPointF g = w.mapToGlobal(p);
    QMouseEvent press(QEvent::MouseButtonPress, p, g, Qt::LeftButton, Qt::LeftButton, {});
    QCoreApplication::sendEvent(&w, &press);
    QMouseEvent release(QEvent::MouseButtonRelease, p, g, Qt::LeftButton, Qt::NoButton, {});
    QCoreApplication::sendEvent(&w, &release);
    QCoreApplication::processEvents();
}

// radio buttons are left out: a second click does not undo them
void collect(QQuickItem *item, QList<QQuickItem *> &out)
{
    if (!item || !item->isVisible()) {
        return;
    }
    if (QByteArray(item->metaObject()->className()).contains("CheckBox") && item->isEnabled()) {
        out << item;
    }
    for (QQuickItem *c : item->childItems()) {
        collect(c, out);
    }
}

QQuickItem *findPaletteBox(QQuickItem *item)
{
    if (item->property("valueRole").toString() == QLatin1String("id")) {
        return item;
    }
    for (QQuickItem *c : item->childItems()) {
        if (QQuickItem *found = findPaletteBox(c)) {
            return found;
        }
    }
    return nullptr;
}

// failures on the page, or -1 if the module does not load
int testPage(const KPluginMetaData &md, const QString &page)
{
    auto engine = std::make_shared<QQmlEngine>();
    auto result = KQuickConfigModuleLoader::loadModule(md, nullptr, {page}, engine);
    KQuickConfigModule *kcm = result.plugin;
    if (!kcm) {
        std::fprintf(stderr, "cannot load %s: %s\n", qPrintable(md.fileName()), qPrintable(result.errorString));
        return -1;
    }
    kcm->load();
    QQuickItem *ui = kcm->mainUi();
    if (!ui) {
        std::fprintf(stderr, "no UI: %s\n", qPrintable(kcm->errorString()));
        delete kcm;
        return -1;
    }
    QQuickWindow w;
    w.resize(1000, 2000);
    ui->setParentItem(w.contentItem());
    ui->setSize(w.size());
    w.show();
    QTest::qWait(1000);

    QList<QQuickItem *> boxes;
    collect(ui, boxes);
    int failures = 0;
    for (QQuickItem *box : std::as_const(boxes)) {
        const QString text = box->property("text").toString();
        // an earlier click on a mixed box can disable the boxes that depend on it
        if (!box->isEnabled()) {
            std::printf("skip  %-8s %s (disabled by an earlier click)\n", qPrintable(page), qPrintable(text));
            continue;
        }
        // a mixed state (no value without a Plasma session) cannot be clicked back to
        const bool mixed = box->property("checkState").toInt() == Qt::PartiallyChecked;
        tap(w, box);
        const bool changed = kcm->needsSave();
        tap(w, box);
        const bool back = mixed || !kcm->needsSave();
        std::printf("%s  %-8s %s%s\n", changed && back ? "ok  " : "FAIL", qPrintable(page), qPrintable(text), mixed ? " (mixed)" : "");
        failures += !(changed && back);
    }
    if (page == QLatin1String("login")) {
        QQuickItem *box = findPaletteBox(ui);
        const QString saved = kcm->property("values").value<QQmlPropertyMap *>()->value(QStringLiteral("systemPalette")).toString();
        if (box && box->property("count").toInt() == 0) {
            std::printf("skip  %-8s no system palettes installed\n", qPrintable(page));
        } else {
            const bool ok = box && box->property("currentValue").toString() == saved;
            std::printf("%s  %-8s palette box shows %s\n", ok ? "ok  " : "FAIL", qPrintable(page), qPrintable(saved));
            failures += !ok;
        }
    }
    if (boxes.isEmpty()) {
        // without a Plasma session every box of a page can be disabled
        const bool plasma = kcm->property("plasmaRunning").toBool();
        std::printf("%s  %-8s no enabled check boxes\n", plasma ? "FAIL" : "skip", qPrintable(page));
        failures += plasma;
    }
    delete kcm;
    return failures;
}
} // namespace

int main(int argc, char **argv)
{
    QTemporaryDir dir;
    if (!dir.isValid()) {
        std::fprintf(stderr, "no temporary directory\n");
        return 2;
    }
    qputenv("XDG_CONFIG_HOME", dir.path().toUtf8());
    qputenv("QT_QPA_PLATFORM", "offscreen");
    QGuiApplication app(argc, argv);
    const KPluginMetaData md(qEnvironmentVariable("SCHIEFER_KCM", QStringLiteral(SCHIEFER_KCM_DEFAULT)));

    int failures = 0;
    // pages of ui/main.qml; the first argument of the module selects one
    for (const char *page : {"colors", "controls", "windows", "desktop", "dock", "login"}) {
        const int f = testPage(md, QString::fromLatin1(page));
        if (f < 0) {
            return 2;
        }
        failures += f;
    }
    std::printf("%d failed\n", failures);
    return failures ? 1 : 0;
}
