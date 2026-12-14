// SPDX-License-Identifier: GPL-2.0-or-later
// Preferences the Schiefer settings module writes into the profile's user.js (each line marked, replaced on every run).
// Lines starting with // are comments and are not copied.

// read chrome/userChrome.css and chrome/userContent.css
user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);

// Scroll bars as in Motif: always shown when there is something to scroll, not as overlay that
// appears only while scrolling; square thumb, arrow buttons at both ends, as wide as in the Schiefer Qt
// style: 13 px here, the settings module writes 15 px with 2 px edges. Colors: common/scrollbars.css.
user_pref("widget.gtk.overlay-scrollbars.enabled", false);
user_pref("widget.non-native-theme.scrollbar.style", 2);
user_pref("widget.non-native-theme.gtk.scrollbar.allow-buttons", true);
user_pref("widget.non-native-theme.gtk.scrollbar.round-thumb", false);
user_pref("widget.non-native-theme.gtk.scrollbar.thumb-size", "1.0");
user_pref("widget.non-native-theme.gtk.scrollbar.thumb-cross-size", 13);
user_pref("widget.non-native-theme.scrollbar.size.override", 13);
