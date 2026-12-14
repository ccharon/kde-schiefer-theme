/*
 * Keys and defaults of the Schiefer options, shared by the readers (kstyle/, kdecoration/, dock/)
 * and the settings module (settings/). kstyle/breeze.kcfg takes its defaults from here;
 * common/make_tables.py copies the backdrop defaults into the plugin's main.xml.
 *
 * Depends only on Qt Core; included through include_directories ../common.
 *
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
#pragma once

#include <QLatin1StringView>

namespace SchieferConfig
{
struct BoolEntry {
    QLatin1StringView group;
    QLatin1StringView key;
    bool fallback;
};

struct IntEntry {
    QLatin1StringView group;
    QLatin1StringView key;
    int fallback;
    int min;
    int max;
};

inline constexpr QLatin1StringView File{"schieferrc"};

// [Style]: Qt style; RadioDiamond and ThinBevels also switch the GTK overlay
inline constexpr BoolEntry RadioDiamond{QLatin1StringView("Style"), QLatin1StringView("RadioDiamond"), false};
inline constexpr BoolEntry ThinBevels{QLatin1StringView("Style"), QLatin1StringView("ThinBevels"), true};
inline constexpr BoolEntry AnimationsEnabled{QLatin1StringView("Style"), QLatin1StringView("AnimationsEnabled"), false};

// [Decoration]
inline constexpr BoolEntry DoubleClickClose{QLatin1StringView("Decoration"), QLatin1StringView("DoubleClickClose"), true};
inline constexpr BoolEntry MotifCorners{QLatin1StringView("Decoration"), QLatin1StringView("MotifCorners"), true};

// [GTK]
inline constexpr BoolEntry MotifColors{QLatin1StringView("GTK"), QLatin1StringView("MotifColors"), true};

// [Mozilla]: Schiefer CSS in the Firefox and Thunderbird profiles
inline constexpr QLatin1StringView MozillaGroup{"Mozilla"};
inline constexpr BoolEntry Firefox{MozillaGroup, QLatin1StringView("Firefox"), false};
inline constexpr BoolEntry Thunderbird{MozillaGroup, QLatin1StringView("Thunderbird"), false};
// Motif look for the form controls of web pages that do not style them
inline constexpr BoolEntry MozillaWebForms{MozillaGroup, QLatin1StringView("WebForms"), true};
// profiles whose prefs.js still holds the Schiefer preferences, because the application was running
inline constexpr QLatin1StringView MozillaPendingReset{"PendingReset"};

inline constexpr QLatin1StringView DockGroup{"Dock"};
inline constexpr BoolEntry FrontPanelColor{DockGroup, QLatin1StringView("FrontPanelColor"), true};
inline constexpr BoolEntry Ledge{DockGroup, QLatin1StringView("Ledge"), true};
inline constexpr BoolEntry EmbossedLabels{DockGroup, QLatin1StringView("EmbossedLabels"), false};
inline constexpr IntEntry TabRaise{DockGroup, QLatin1StringView("TabRaise"), 3, 0, 16};

// Backdrop plugin, group General of each desktop's wallpaper config (not schieferrc)
namespace Backdrop
{
inline constexpr BoolEntry PerDesktop{QLatin1StringView("General"), QLatin1StringView("PerDesktop"), true};
inline constexpr BoolEntry Crossfade{QLatin1StringView("General"), QLatin1StringView("Crossfade"), false};
}

inline constexpr int clamp(const IntEntry &e, int value)
{
    return value < e.min ? e.min : value > e.max ? e.max : value;
}
}
