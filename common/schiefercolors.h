/*
 * Schiefer color core after Motif (C++ version of schiefercolors.py).
 *
 * Motif derives foreground, top and bottom shadow and select color from a background color.
 * The formula is taken exactly from Motif 2.3.8
 * (lib/Xm/Color.c: Brightness, CalculateColorsFor{Light,Dark,Medium}Background,
 * CalculateColorsRGB; constants from lib/Xm/ColorP.h and lib/Xm/Xm.h.in),
 * Copyright (c) 1987-2012 The Open Group, LGPL-2.1-or-later.
 *
 * Like Motif it computes with 16 bits per channel (QColor::rgba64(); an 8-bit color c
 * becomes c * 257 as XQueryColor does on TrueColor screens) and C integer division.
 * The result is a 16-bit QColor; Qt rounds to 8 bit (round(v / 257)). common/schiefercolors.py
 * computes the same way; common/test_colors.py checks this. RAMP_DELTA comes from schiefercolors.py
 * through common/make_tables.py.
 *
 * Depends only on QColor; included by kdecoration/, kstyle/, dock/ and settings/ (include_directories ../common).
 *
 * SPDX-License-Identifier: LGPL-2.1-or-later
 */
#pragma once

#include <QColor>

#include <array>
#include <algorithm>
#include <cmath>

namespace SchieferColors
{
// lib/Xm/ColorP.h
inline constexpr int XmMAX_SHORT = 65535;
inline constexpr int XmCOLOR_PERCENTILE = XmMAX_SHORT / 100;

inline constexpr double XmRED_LUMINOSITY = 0.30;
inline constexpr double XmGREEN_LUMINOSITY = 0.59;
inline constexpr double XmBLUE_LUMINOSITY = 0.11;

inline constexpr int XmINTENSITY_FACTOR = 75;
inline constexpr int XmLIGHT_FACTOR = 0;
inline constexpr int XmLUMINOSITY_FACTOR = 25;

inline constexpr int XmCOLOR_LITE_SEL_FACTOR = 15; // toward black
inline constexpr int XmCOLOR_LITE_BS_FACTOR = 40;
inline constexpr int XmCOLOR_LITE_TS_FACTOR = 20;

inline constexpr int XmCOLOR_DARK_SEL_FACTOR = 15; // toward white
inline constexpr int XmCOLOR_DARK_BS_FACTOR = 30;
inline constexpr int XmCOLOR_DARK_TS_FACTOR = 50;

inline constexpr int XmCOLOR_HI_SEL_FACTOR = 15;
inline constexpr int XmCOLOR_HI_BS_FACTOR = 40;
inline constexpr int XmCOLOR_HI_TS_FACTOR = 60;

inline constexpr int XmCOLOR_LO_SEL_FACTOR = 15;
inline constexpr int XmCOLOR_LO_BS_FACTOR = 60;
inline constexpr int XmCOLOR_LO_TS_FACTOR = 50;

// lib/Xm/Xm.h.in: defaults of the XmScreen resources (percent); Color.c: GetDefaultThresholdsForScreen
inline constexpr int XmCOLOR_LITE_THRESHOLD = 93 * XmCOLOR_PERCENTILE;
inline constexpr int XmCOLOR_DARK_THRESHOLD = 20 * XmCOLOR_PERCENTILE;
inline constexpr int XmFOREGROUND_THRESHOLD = 70 * XmCOLOR_PERCENTILE;

enum class Model { Dark, Medium, Light };

struct MotifColors {
    QColor foreground;
    QColor topShadow;
    QColor bottomShadow;
    QColor select;
    Model model;
};

// Color.c: Brightness(), 0 ... 65535
inline int brightness16(int red, int green, int blue)
{
    const int intensity = (red + green + blue) / 3;
    const int luminosity = int((XmRED_LUMINOSITY * float(red)) + (XmGREEN_LUMINOSITY * float(green)) + (XmBLUE_LUMINOSITY * float(blue)));
    const int maxprimary = qMax(red, qMax(green, blue));
    const int minprimary = qMin(red, qMin(green, blue));
    const int light = (minprimary + maxprimary) / 2;
    return ((intensity * XmINTENSITY_FACTOR) + (light * XmLIGHT_FACTOR) + (luminosity * XmLUMINOSITY_FACTOR)) / 100;
}

inline int brightness16(const QColor &c)
{
    const QRgba64 v = c.rgba64();
    return brightness16(v.red(), v.green(), v.blue());
}

// Color.c: CalculateColorsRGB() with CalculateColorsFor{Dark,Light,Medium}Background()
// Shadows and select keep the alpha of bg; the foreground is always opaque.
inline MotifColors motifColors(const QColor &bg)
{
    const QRgba64 v = bg.rgba64();
    const int rgb[3] = {v.red(), v.green(), v.blue()};
    const int b = brightness16(rgb[0], rgb[1], rgb[2]);

    auto towardBlack = [&rgb, &bg](int f) {
        int o[3];
        for (int i = 0; i < 3; ++i) {
            o[i] = rgb[i] - (rgb[i] * f) / 100;
        }
        return QColor::fromRgba64(quint16(o[0]), quint16(o[1]), quint16(o[2]), bg.rgba64().alpha());
    };
    auto towardWhite = [&rgb, &bg](int f) {
        int o[3];
        for (int i = 0; i < 3; ++i) {
            o[i] = rgb[i] + f * (XmMAX_SHORT - rgb[i]) / 100;
        }
        return QColor::fromRgba64(quint16(o[0]), quint16(o[1]), quint16(o[2]), bg.rgba64().alpha());
    };

    MotifColors m;
    m.foreground = b > XmFOREGROUND_THRESHOLD ? QColor(0, 0, 0) : QColor(255, 255, 255);
    if (b < XmCOLOR_DARK_THRESHOLD) {
        m.model = Model::Dark;
        m.select = towardWhite(XmCOLOR_DARK_SEL_FACTOR);
        m.bottomShadow = towardWhite(XmCOLOR_DARK_BS_FACTOR);
        m.topShadow = towardWhite(XmCOLOR_DARK_TS_FACTOR);
    } else if (b > XmCOLOR_LITE_THRESHOLD) {
        m.model = Model::Light;
        m.select = towardBlack(XmCOLOR_LITE_SEL_FACTOR);
        m.bottomShadow = towardBlack(XmCOLOR_LITE_BS_FACTOR);
        m.topShadow = towardBlack(XmCOLOR_LITE_TS_FACTOR);
    } else {
        m.model = Model::Medium;
        // C division truncates toward zero (BS: negative numerator)
        m.select = towardBlack(XmCOLOR_LO_SEL_FACTOR + (b * (XmCOLOR_HI_SEL_FACTOR - XmCOLOR_LO_SEL_FACTOR) / XmMAX_SHORT));
        m.bottomShadow = towardBlack(XmCOLOR_LO_BS_FACTOR + (b * (XmCOLOR_HI_BS_FACTOR - XmCOLOR_LO_BS_FACTOR) / XmMAX_SHORT));
        m.topShadow = towardWhite(XmCOLOR_LO_TS_FACTOR + (b * (XmCOLOR_HI_TS_FACTOR - XmCOLOR_LO_TS_FACTOR) / XmMAX_SHORT));
    }
    return m;
}

inline QColor topShadow(const QColor &bg)
{
    return motifColors(bg).topShadow;
}

inline QColor bottomShadow(const QColor &bg)
{
    return motifColors(bg).bottomShadow;
}

inline QColor selectColor(const QColor &bg)
{
    return motifColors(bg).select;
}

inline QColor foregroundColor(const QColor &bg)
{
    return motifColors(bg).foreground;
}

// WCAG relative luminance and contrast ratio
inline double luminance(const QColor &c)
{
    const auto ch = [](int v) {
        const double s = v / 255.0;
        return s <= 0.03928 ? s / 12.92 : std::pow((s + 0.055) / 1.055, 2.4);
    };
    return 0.2126 * ch(c.red()) + 0.7152 * ch(c.green()) + 0.0722 * ch(c.blue());
}

inline double contrast(const QColor &a, const QColor &b)
{
    const double la = luminance(a), lb = luminance(b);
    return (std::max(la, lb) + 0.05) / (std::min(la, lb) + 0.05);
}

// Fill of a checked radio button: the highlight color (CDE enableToggleColor), moved away from the
// background in 5 % steps while the two are closer than 1.5:1
inline QColor radioFill(const QColor &highlight, const QColor &bg)
{
    const QColor white(Qt::white), black(Qt::black);
    QColor target = luminance(highlight) > luminance(bg) ? white : black;
    if (contrast(target, bg) < 1.5) {
        target = contrast(white, bg) > contrast(black, bg) ? white : black;
    }
    QColor c = highlight;
    for (int step = 1; step <= 20 && contrast(c, bg) < 1.5; ++step) {
        const double t = step * 0.05;
        c = QColor(std::lround(highlight.red() + (target.red() - highlight.red()) * t),
                   std::lround(highlight.green() + (target.green() - highlight.green()) * t),
                   std::lround(highlight.blue() + (target.blue() - highlight.blue()) * t));
    }
    return c;
}
// BEGIN generated by common/make_tables.py from schiefercolors.py
inline constexpr int RAMP_DELTA[6][3] = {{-20, -23, -27}, {-10, -11, -13}, {0, 0, 0}, {10, 11, 11}, {22, 22, 21}, {36, 35, 33}};
// END generated

// Six levels of the backdrop pattern around base (level 2); a channel that would leave 0..255 is
// shifted as a whole, so the relief stays.
inline std::array<QColor, 6> ramp(const QColor &base)
{
    const int b[3] = {base.red(), base.green(), base.blue()};
    int shift[3];
    for (int k = 0; k < 3; ++k) {
        const int lo = b[k] + RAMP_DELTA[0][k], hi = b[k] + RAMP_DELTA[5][k];
        shift[k] = hi > 255 ? 255 - hi : lo < 0 ? -lo : 0;
    }
    std::array<QColor, 6> out;
    for (int lv = 0; lv < 6; ++lv) {
        out[lv] = QColor(b[0] + RAMP_DELTA[lv][0] + shift[0], b[1] + RAMP_DELTA[lv][1] + shift[1], b[2] + RAMP_DELTA[lv][2] + shift[2]);
    }
    return out;
}
} // namespace SchieferColors
