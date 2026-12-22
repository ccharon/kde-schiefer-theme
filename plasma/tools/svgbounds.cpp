// SPDX-License-Identifier: GPL-2.0-or-later
// svgbounds <file.svg[z]> <element-id>...: prints element sizes as Plasma sees them
#include <QGuiApplication>
#include <QSvgRenderer>
#include <cstdio>
int main(int argc, char **argv) {
    QGuiApplication app(argc, argv);
    if (argc < 2) {
        fprintf(stderr, "usage: svgbounds <file.svg[z]> <element-id>...\n");
        return 1;
    }
    QSvgRenderer r(QString::fromLocal8Bit(argv[1]));
    if (!r.isValid()) {
        fprintf(stderr, "cannot read %s\n", argv[1]);
        return 1;
    }
    // the renderer cannot list IDs, so read them from the command line
    int missing = 0;
    for (int i = 2; i < argc; ++i) {
        if (!r.elementExists(QString::fromLocal8Bit(argv[i]))) {
            printf("%s=missing\n", argv[i]);
            ++missing;
            continue;
        }
        QRectF b = r.boundsOnElement(argv[i]);
        printf("%s=%gx%g\n", argv[i], b.width(), b.height());
    }
    return missing ? 1 : 0;
}
