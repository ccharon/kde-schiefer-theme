# Schiefer

A Motif/CDE look for KDE Plasma 6, derived from Breeze. Spacing and behavior stay as in Breeze; only the
drawing changes: bevels as in CDE (light top left, dark bottom right; 1 px on controls, 2 px on window
frames), sunken fields, raised buttons, etched text on disabled controls and a light slate blue palette.
Every Motif feature that can reasonably be switched off has an option in **System Settings > Colors & Themes > Schiefer**; the default is
the CDE behavior.

The user interface is available in English and German. The boot screen is English only.

## Overview

![Schiefer desktop: control panel, System Settings, KWrite and the front panel](docs/screenshots/desktop.png)

System Settings shows the Schiefer module, where the six palettes are chosen.

<table>
<tr>
<td colspan="2">
<img src="docs/screenshots/front-panel.png" width="100%" alt="Front panel"><br>
<b>Front panel</b> (<code>schiefer-dock</code>). Launchers with drawers behind the arrows, the console
with lock, busy lamp, EXIT and the workspace switch, end pieces with handles. Drawers turn their arrow yellow
when an entry wants attention. A drawer can be a performance meter as in Solaris CDE: one bar per sensor in
the panel, the chart of Plasma's System Monitor in the drawer. Files dropped onto a drawer icon or a drawer entry
go to it as in Dolphin: an application opens them, a folder copies or moves them, the trash takes them. A drawer
can have its own command for dropped files instead (CDE `DROP_ACTION`); dropped applications are installed.
The trash drawer shows whether the trash is full and empties it from the open drawer.
</td>
</tr>
<tr>
<td colspan="2">
<img src="docs/screenshots/control-panel.png" width="190" align="left" alt="Control panel">
<b>Control panel</b> (<code>schiefer-dock</code>). Status tiles with the system tray entries and the icon box
in the top left corner, similar to the twm icon manager. Minimized windows are raised, open ones flat, the
active one in the active title color. When the icon box runs out of room, windows of one application share
an entry; on the active application it opens a list.
</td>
</tr>
<tr>
<td colspan="2">
<img src="docs/screenshots/windows.png" width="606" alt="Window decoration and Qt style"><br>
<b>Window decoration and widgets</b> (<code>schiefer-kde</code>, <code>schiefer-themes</code>). 2 px
frame bevels with window menu, minimize, maximize and close buttons; the frame follows the KDE border size.
Qt and GTK controls with 1 px bevels.
</td>
</tr>
<tr>
<td width="50%" valign="top">
<img src="docs/screenshots/boot-boot.png" width="100%" alt="Boot screen"><br>
<b>Boot screen</b> (<code>schiefer-plymouth</code>). Machine banner, systemd units as they start and a
progress bar.
</td>
<td width="50%" valign="top">
<img src="docs/screenshots/boot-password.png" width="100%" alt="Passphrase prompt on the boot screen"><br>
<b>Passphrase prompt</b> (<code>schiefer-plymouth</code>). Motif dialog for systemd-cryptsetup and ZFS passphrases.
</td>
</tr>
<tr>
<td colspan="2">
<img src="docs/screenshots/login.png" width="100%" alt="Login screen"><br>
<b>Login screen</b> (<code>schiefer</code>). Layout of the CDE login (dtlogin): picture field, user name
first, then the password; session, keyboard layout and power actions under Options. The lock screen uses the same kit.
</td>
</tr>
</table>

## Parts

| Directory | Content |
|---|---|
| `kdecoration/` | window decoration (plugin ID `schiefer`) |
| `kstyle/` | Qt widget style, fork of Breeze 6.7.6 (key `Schiefer`); updating: `UPSTREAM.md` |
| `common/` | color core: the Motif formula for light, shadow and select colors from Motif 2.3.8 `lib/Xm/Color.c` (LGPL-2.1+) and the backdrop ramp, as C++ header and Python module; `schiefercolors.py` is the source of the Motif constants, ramp, backdrop base color and pattern list, `palettes/Schiefer.toml` of the default colors; `make_tables.py` writes them into the files that cannot import Python |
| `palettes/`, `colors/` | six palettes (Schiefer, Broica, Sandstein, Jade, Granit, Basalt) and the KDE color schemes generated from them; Broica is the CDE default palette, lightened, with menu bar and menus in its own color as in CDE; menus of the desktop, the panels and the window menu take the front panel color in every palette, as dtwm draws them |
| `plasma/` | generator for the Plasma style `schiefer` |
| `gtk/Schiefer/` | GTK 3/4 theme on top of Breeze GTK; optional parts are `opt-*.css`, listed in `options.txt` |
| `cursors/` | generator for the cursor theme `Schiefer` (vector versions of the X11 core cursors) |
| `kwin/tabbox/` | window switcher (Alt+Tab) |
| `wallpaper/` | tiled patterns, wallpaper package generator, `schiefer-wallpaper`, and the backdrop plugin `org.kde.schiefer.backdrop` with a pattern and color per virtual desktop |
| `dock/` | Plasma widgets in the style of the CDE front panel: drawer, console, icon box, end pieces, status tiles |
| `greeter/` | SDDM login, lock screen, and the shared Motif QML kit used by splash and logout |
| `lookandfeel/` | global theme `Schiefer` including splash screen and logout dialog |
| `plymouth/` | boot screen: Plymouth script theme with machine banner, systemd units as they start, progress bar and passphrase prompt; generator, dracut module, test tools |
| `konsole/` | Konsole color schemes and profiles `Schiefer` and `Schiefer Broica` (black on the light text field of the palette, contrast-checked by `make_konsole.py`), the Midnight Commander skin shared by both, and kmscon palettes in the colors of the boot screen, one per palette (`kmscon/<palette>.conf`) |
| `mozilla/` | `userChrome.css` and `userContent.css` for Firefox and Thunderbird (menus, buttons, fields, lists, tab strip, scroll bars in Motif style); adapting to new Mozilla versions: `mozilla/README.md` |
| `settings/` | System Settings module `kcm_schiefer` for options, palettes and the login screen; kded module for the exact GTK colors and the Firefox and Thunderbird profiles; KAuth helper for the settings of all users; lock screen refresh at login |
| `packaging/` | ebuild templates for `x11-themes/schiefer{,-kde,-themes,-dock,-backdrop,-plymouth}` |

## Installation (Gentoo)

The ebuilds live in the overlay [schiefer-overlay](https://github.com/ccharon/schiefer-overlay):

```bash
eselect repository add schiefer-overlay git https://github.com/ccharon/schiefer-overlay.git
emaint sync -r schiefer-overlay
emerge -av x11-themes/schiefer
```

Then select **System Settings > Global Theme > Schiefer** with **Desktop and window layout**
checked (this builds the dock, icon box and status tiles and replaces the existing panels),
choose the GTK theme under **Application Style > GTK Theme**, and press **Defaults** once in
**Colors & Themes > Schiefer**. To rebuild only the panels later: **Add Panel > Schiefer Front Panel**, or
`qdbus6 org.kde.plasmashell /PlasmaShell evaluateScript "$(cat /usr/share/schiefer/dock/layout.js)"`.

| Package | Content |
|---|---|
| `schiefer-kde` | window decoration and Qt style |
| `schiefer-themes` | color schemes, Plasma style, GTK theme, cursors, window switcher, image wallpaper, `schiefer-wallpaper`, Konsole schemes and profiles, mc skin, kmscon palettes, Firefox and Thunderbird CSS |
| `schiefer-dock` | dock widgets |
| `schiefer-backdrop` | backdrop plugin |
| `schiefer-plymouth` | boot screen (Plymouth theme and dracut module) |
| `schiefer` | global theme, lock screen, SDDM theme, settings module; pulls in all of the above |

Each part comes with a USE flag of `x11-themes/schiefer`, all enabled by default: `backdrop`, `dock`,
`kde` (schiefer-kde), `plymouth` and `themes`. To leave a part out, for example the boot screen and the dock:

```bash
echo "x11-themes/schiefer -plymouth -dock" >> /etc/portage/package.use/schiefer
```

Without `dock` the global theme's layout sets up the Plasma default panel, without `backdrop` the image wallpaper.

Boot screen: with `schiefer-plymouth` installed, run `plymouth-set-default-theme -R schiefer` as root. This
rebuilds the initramfs with dracut. The kernel command line needs `splash`. The previous theme comes back with
`plymouth-set-default-theme -R <name>`.

Other distributions: each part builds with CMake or a Python generator; the ebuilds show the steps.

## Configuration

**System Settings > Colors & Themes > Schiefer**, or `systemsettings kcm_schiefer [page]` with the page
`colors`, `controls`, `windows`, `desktop`, `dock` or `login`. **Defaults** sets all options to the Motif
defaults and leaves the palettes alone. Everything except the Login page section "For all users" affects only
the current user. Options for the desktop, the panels and the backdrop need a running Plasma session.

| Page | Option | Type | Default | Effect | Stored in |
|---|---|---|---|---|---|
| Colors | Palette | choice | Schiefer | color scheme and desktop colors of the pattern backdrop | `kdeglobals [General] ColorScheme`, backdrop plugin |
| Colors | Exact Motif edge and select colors | on/off | on | exact Motif edge and select colors in GTK, appended to `~/.config/gtk-{3,4}.0/colors.css` by the kded module `kded_schiefer` whenever kde-gtk-config rewrites the file | `schieferrc [GTK] MotifColors` |
| Colors | Firefox | on/off | off | Schiefer CSS in every Firefox profile (see below) | `schieferrc [Mozilla] Firefox` |
| Colors | Thunderbird | on/off | off | Schiefer CSS in every Thunderbird profile (see below) | `schieferrc [Mozilla] Thunderbird` |
| Colors | Web pages | on/off | on | Motif form controls on web pages and in mails, in the profiles that have the Schiefer CSS; pages that style their controls keep their look | `schieferrc [Mozilla] WebForms` |
| Controls | Radio buttons | round/diamond | round | sunken diamond as in Motif 1.2 or round as in CDE (Qt, GTK, Firefox and Thunderbird) | `schieferrc [Style] RadioDiamond`, GTK overlay |
| Controls | Edges | 1 px/2 px | 1 px | edges on buttons, fields, lists and scroll bars: 1 px as in CDE, 2 px as in Motif 1.2 (Qt, GTK, Firefox and Thunderbird) | `schieferrc [Style] ThinBevels`, GTK overlay |
| Controls | Animated transitions | on/off | off | Breeze transitions in the Qt style | `schieferrc [Style] AnimationsEnabled` |
| Controls | Motif header bar | on/off | on | header bar for GTK applications with client-side decorations | GTK overlay |
| Windows | Double-click closes | on/off | on | double click on the window menu button closes the window; a single click opens the menu after the double-click interval | `schieferrc [Decoration] DoubleClickClose` |
| Windows | Corner grips | on/off | on | frame corners up to the notches resize diagonally | `schieferrc [Decoration] MotifCorners` |
| Windows | Window switcher | on/off | on | Alt+Tab in Motif style | `kwinrc [TabBox] LayoutName` |
| Windows | KWin and Plasma animations | on/off | on | off sets the animation speed to instant | `kdeglobals [KDE] AnimationDurationFactor` |
| Windows | Schiefer cursors | on/off | on | Schiefer cursors instead of Breeze | `kcminputrc [Mouse] cursorTheme` |
| Desktop | Schiefer pattern backdrop | on/off | on | backdrop plugin instead of an image wallpaper | desktops |
| Desktop | Per desktop | on/off | on | own pattern and color per virtual desktop | plugin `PerDesktop` |
| Desktop | Crossfade | on/off | off | crossfade when switching desktops | plugin `Crossfade` |
| Desktop | Right click | on/off | on | right click on the desktop opens the application menu | appletsrc `[ActionPlugins][0]` |
| Desktop | Middle click | on/off | on | middle click on the desktop shows the window list | appletsrc `[ActionPlugins][0]` |
| Desktop | Kicker | on/off | on | application menu with submenus (Kicker) instead of Kickoff | panel |
| Dock | Front panel color | on/off | on | dock, its panels and drawers in the CDE front panel color of the palette | `schieferrc [Dock] FrontPanelColor` |
| Dock | Ledge | on/off | on | raised ledge along the bottom of the dock, only under Schiefer widgets | `schieferrc [Dock] Ledge` |
| Dock | Embossed labels | on/off | off | entries of drawers and of the status list white with a dark shadow, as in CDE; readable on dark front panel colors | `schieferrc [Dock] EmbossedLabels` |
| Dock | Tab height | 0-16 px | 3 | how far the drawer tabs and end piece buttons grow upward; what does not fit above the widget makes the tab taller downward | `schieferrc [Dock] TabRaise` |
| Login | Schiefer lock screen | on/off | on | copy of the Plasma shell with the Schiefer lock screen; follows the palette of the user | `~/.local/share/plasma/shells/` |
| Login | System palette | choice | Schiefer | palette of the login screen and the boot screen for all users | `/etc/schiefer/palette` |
| Login | Login backdrop | `1`-`8` or `#rrggbb` | `1` | twill backdrop of the login screen: desktop color of the system palette or a fixed color | `/etc/schiefer/backdrop` |

**Defaults** leaves the Firefox and Thunderbird options unchanged. Turned on, each profile listed in
`profiles.ini` (`~/.mozilla/firefox`, `~/.config/mozilla/firefox`, `~/.thunderbird`) gets a copy of
`/usr/share/schiefer/mozilla` in `chrome/schiefer/` and `schiefer-colors.css` with the Motif colors of the current
color scheme and the edge width. The options "Web pages" and "Radio buttons" decide whether `forms.css` and
`diamond.css` hold their rules or only a comment. `userChrome.css`, `userContent.css` and `user.js` get lines marked `/* schiefer-mozilla */` at the
top or end; the user's own lines stay. `user.js` turns on `toolkit.legacyUserProfileCustomizations.stylesheets`
and Motif-like scroll bars. The kded module rewrites the colors on every color scheme change and the files on every change of these
options, and at login it
refreshes the copies after a package update and adds profiles made since. Firefox and Thunderbird read the CSS
only at startup. The first time a profile is turned on, its own values of these preferences are saved in
`schiefer-prefs.js` in the profile. Turned off, the copies and marked lines go away, and `prefs.js` gets the saved
values back; for a profile in use that happens at the next login. A profile that had the CSS before version 0.8.12
has no saved values and gets the Firefox or Thunderbird defaults back.

The two settings for all users ask for the administrator password (polkit action
`org.kde.schiefer.system.apply`). They write the colors and the backdrop into
`/usr/share/sddm/themes/schiefer/theme.conf.user` and the tile to `/var/lib/schiefer/sddm-backdrop.png`. Other
keys in `theme.conf.user` stay. A background image chosen on the SDDM settings page stays until the backdrop is
changed. The SDDM settings page deletes the previous background file when it sets or clears one, also the tile
in `/var/lib/schiefer`. It copies the new image into the theme directory and keeps the old setting if a file of
the same name is already there. An empty or missing background file shows the twill in `backgroundColor`. The
boot screen takes the system palette at the next initramfs build (dracut).

The SDDM theme reads `/usr/share/sddm/themes/schiefer/theme.conf`, overridden by `theme.conf.user`:

| Key | Type | Default | Effect |
|---|---|---|---|
| `hostName` | text | system host name | name in the greeting "Welcome to <name>" |
| `subtitle` | text | empty | line below the host name; empty hides the line |
| `fontSize` | points | system font, at least 10 | text size |
| `logo` | file | empty: emblem (workstation with a globe) | image in the picture panel on the left, path relative to the theme or absolute; the user picture replaces it after the user name |
| `background`, `backgroundColor`, `dialogColor`, `textColor`, `fieldColor`, `fieldTextColor`, `activeColor`, `activeTextColor`, `alertColor` | file, colors | system palette | appearance |

### Keyboard in the dock

Plasma moves the keyboard focus to the panels with Meta+Alt+P.

| Key | Effect |
|---|---|
| Tab, Shift+Tab | next or previous widget |
| Arrow keys | entry in that direction; along the panel on to the next widget |
| Enter, Space | activates the entry; on a window group opens the list of its windows |
| Shift+Enter | on a drawer icon: new instance |
| Menu, Shift+F10 | context menu of a window (also to minimize it), tray entry or drawer entry |
| Escape | closes the drawer or list, or leaves the panel |

## Development

```bash
python3 palettes/make_palette.py           # colors/*.colors from palettes/*.toml (--report: figures only)
python3 common/make_tables.py              # constants, ramp, patterns, "Schiefer" defaults and VERSION into C++, JS, QML, kcfg, metadata
tools/check-generated.sh                   # every generator with --check: exit 1 if committed output is out of date
tools/run-tests.sh                         # all tests that need no session, built in a temporary directory
python3 common/test_colors.py              # Python, C++ and JS color code agree; tables up to date (needs node)
tools/screenshot.sh out.png dolphin kwrite # isolated KWin session with all parts from the source tree
kstyle/render.sh out.png                   # Qt gallery offscreen
greeter/test-sddm.sh out.png               # SDDM theme offscreen
SCHIEFER_TEST_STAGE=empty SCHIEFER_TEST_HOST=workstation LC_ALL=C.UTF-8 \
  greeter/test-sddm.sh greeter/sddm/schiefer/preview.png 1280 800   # preview on the SDDM settings page
BR_WIDTH=960 BR_HEIGHT=600 SCHIEFER_TEST_HOST=workstation SCHIEFER_TEST_USER="Jane Doe" LC_ALL=C.UTF-8 \
  greeter/test-lnf.sh splash out.png       # then scaled to 640x400 as lookandfeel/.../previews/splash.png
greeter/test-lock.sh out.png dialog        # lock screen in an isolated session
greeter/test-keys.sh                       # keyboard handling of lock screen and login (qmltestrunner)
dock/test-keys.sh                          # keyboard handling of the dock widgets (qmltestrunner)
python3 plymouth/make_plymouth.py          # boot screen images and script template
python3 konsole/make_konsole.py            # Konsole schemes and profiles; fails if a color pair is hard to read
PLY_PREFIX=... plymouth/test-plymouth.sh out.png [boot|password|shutdown]   # see plymouth/README.md
tools/make-dist.sh                         # release tarball and ebuilds in dist/ (needs a committed tree; SCHIEFER_DIRTY=1 warns only)
QT_PLUGIN_PATH=settings/build/bin kcmshell6 kcm_schiefer   # settings module from the build directory
cmake -S settings/test -B settings/test/build -G Ninja && cmake --build settings/test/build \
  && ctest --test-dir settings/test/build  # settings library and module, offscreen
```

The images in `docs/screenshots/` come from `tools/screenshot.sh`, `plymouth/test-plymouth.sh` and
`greeter/test-sddm.sh` at 1280×800 and scale 1. The crops of the front panel, control panel and window are
enlarged 2× without smoothing.
`tools/screenshot.sh` documents its environment variables (`BR_WIDTH`, `BR_SCALE`, `BR_DATA_DIRS`,
`BR_SHELL_CMD`, ...) in its header. Build directories are `<part>/build` (`cmake -S <part> -B <part>/build -G Ninja`).

Versions: raise `VERSION` and run `common/make_tables.py`, which copies it into the metadata files, in the
first commit after a release. Local builds then never carry the name of a
published tarball. `tools/make-dist.sh` refuses a version whose tag is on another commit.

Releases: commit, run `tools/make-dist.sh`, attach `dist/schiefer-<version>.tar.xz` to a GitHub release
`v<version>`, and copy the ebuilds from `dist/overlay` into the overlay with a new Manifest.

## Known limitations

- Plasma 6 cannot tile image wallpapers; the backdrop plugin does it with a shader. The image wallpaper and
  `schiefer-wallpaper` remain as a fallback.
- CSS cannot compute the Motif formula, so the GTK theme itself uses fixed fractions
  (`gtk/tools/retro_colors.py` reports the deviation per palette). "Exact Motif edge and select colors" replaces them with the
  exact colors. kde-gtk-config rewrites `colors.css` on every color scheme change, so after a change in
  System Settings the kded module appends the exact colors again. GTK3 applications pick them up right away,
  GTK4 applications at their next start.
  CSS cannot draw the notches of the KWin frame.
- The Plasma style draws panels, dialogs, tooltips, buttons, fields, check boxes, radio buttons, sliders,
  switches, scroll bars, tabs and list items. Progress bars, the calendar and other widgets in Plasma popups
  keep the Breeze look.
- Uninstalling `schiefer` leaves the Firefox and Thunderbird profiles changed. Turn both options off first.
- The dock's system tray features rely on Plasma internals; see "Plasma internals used by the dock" in `UPSTREAM.md`.
- The lock screen is a copy of the Plasma shell package, because Plasma 6 loads the lock screen only from the
  shell package. A login script refreshes the copy after updates. Turn the Schiefer lock screen off before
  uninstalling; otherwise remove `~/.local/share/plasma/shells/org.kde.plasma.desktop` afterwards.
- The splash screen always uses the Schiefer palette for its pattern.
- The image wallpaper package has the pattern at one image pixel per texel; on HiDPI screens its texels are
  smaller than those of the Schiefer pattern plugin and `wallpaper/apply.sh`.
- The login screen takes the user picture from SDDM, which looks for `<FacesDir>/<user>.face.icon` (default `/usr/share/sddm/faces`),
  then `~/.face.icon` (only if the `sddm` user can enter the home directory and read the file), then
  `/var/lib/AccountsService/icons/<user>`. SDDM's generic face counts as no picture; the emblem stays. As in Breeze,
  the full name and the picture appear only up to SDDM's `DisableAvatarsThreshold` users (default 7)
  and only when SDDM lists all users; above that the panel shows the typed login name and the emblem.
- Applying the global theme with "Desktop and window layout" sets the title bar buttons to M / IAX as
  System Settings defaults. Other global themes do not reset them; remove `ButtonsOnLeft` and
  `ButtonsOnRight` from `~/.config/kdedefaults/kwinrc` [org.kde.kdecoration2] to get the KWin defaults back.
- The boot screen draws text from glyph images, because Plymouth 22 has no fonts in the initramfs. With
  Plymouth's device scale 2 (HiDPI laptops) Plymouth enlarges these images, so the text is slightly soft.
  `DeviceScale=1` in `/etc/plymouth/plymouthd.conf` avoids it (see `plymouth/README.md`).

## License

GPL-2.0-or-later, except the color formula (LGPL-2.1-or-later, Motif), the CDE icons in `dock/common/cde/` and `greeter/kit/CdeLamp.js`
(LGPL-2.0-or-later, CDE) and the files taken from Breeze, KDecoration and Quicklaunch, which keep their SPDX headers
(some under MIT). The glyph images of the boot screen are rendered from Noto Sans
and Noto Sans Mono (SIL Open Font License 1.1, `LICENSES/OFL-1.1.txt`).
