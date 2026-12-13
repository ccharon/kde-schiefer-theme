# Instructions for an AI agent: adapting to a new Firefox or Thunderbird

You maintain CSS that gives Firefox and Thunderbird a Motif/CDE look. Mozilla changes the user
interface between major versions: elements get new IDs, CSS variables are renamed, parts move into
shadow DOM. Your task after such an update is to find what no longer matches and fix it, without
changing the look. Read `README.md` first; it lists what the CSS covers.

## The look (do not change it while adapting)

- Colors only from `schiefer-colors.css` (`--cde-{bg,fg,ts,bs,sel}-N`, `--cde-highlight-{bg,fg}`).
  Never write a color value into the CSS. Sets: 4 text fields and lists, 5 main window, 6 menus and
  dialogs, 8 front panel (Thunderbird spaces bar), 1 active title.
- Text uses only foreground colors: `--cde-fg-N` of the surface it stands on, or `--cde-highlight-fg`
  on the selection. Never use a background color (`--cde-bg-N`) as text color, also not for links or
  URLs: in Broica, set 1 is light orange and set 6 light blue, so text in one on the other cannot be
  read. CDE has no link color; links use the text color. Readability must come from contrast in
  lightness, never from hue alone: check every text with the Broica palette as well.
- Edges are 1 px and drawn with `box-shadow: inset`, through the variables `--m-raised`, `--m-sunken`,
  `--m-raised-6`, `--m-sunken-6` from `common/motif.css`. They take no space. Never change Mozilla's
  sizes, paddings or margins to make room for an edge.
- Raised: light (ts) top and left, dark (bs) bottom and right. Sunken: the other way round.
- Square corners. Menus: set 6, raised frame, the active item sunken (etched in). Push buttons raised,
  pressed sunken in the select color. Tool bar buttons flat, raised under the pointer.
- Rules that override Mozilla need `!important`. User style sheets come before author sheets otherwise.
- Prefer overriding Mozilla's design tokens (CSS variables) over structural selectors. Tokens survive
  more updates.

## Files

- `common/motif.css`: toolkit widgets used by both applications (menupopup, panel, menu bar, buttons,
  text fields, lists, separators). Change it only for things both applications share.
- `firefox/chrome.css`, `thunderbird/chrome.css`: one application each.
- `tools/make_colors.py` and `mozillaColors()` in `settings/lib/schiefersettings.cpp`: generate the colors;
  usually unaffected by updates.
- The settings module copies the files into the profiles (`mozillaInstall()` in the same file); usually
  unaffected. A new file in `common/` or an application directory must be added to
  `mozillaInstall()` and to `tools/shot.sh`.
- `tools/shot.sh`: your test tool.

## Workflow

1. **Version.** `firefox --version` / `thunderbird --version`. Note the old version from the
   "Tested with" table in `README.md`.
2. **Screenshots before you change anything.** `tools/shot.sh` starts the application with a throwaway
   profile in Xvfb, installs the CSS and saves a screenshot. Take every view of the checklist below,
   with the Schiefer palette and with a dark one:
   ```bash
   tools/shot.sh firefox /tmp/ff-main.png https://example.org
   tools/shot.sh firefox /tmp/ff-main-basalt.png https://example.org ../colors/SchieferBasalt.colors
   tools/shot.sh firefox /tmp/ff-main-broica.png https://example.org ../colors/SchieferBroica.colors
   PLAIN=1 tools/shot.sh firefox /tmp/ff-plain.png https://example.org     # without the CSS
   FIREFOX=/path/to/firefox tools/shot.sh firefox ...                       # another binary
   ```
   Look at the images and crop or zoom where needed (`magick in.png -crop WxH+X+Y -scale 200% out.png`).
   Compare with `docs/*.png`, which show the intended look.
3. **Find the changed parts.** Unpack Mozilla's own CSS and markup:
   ```bash
   mkdir -p /tmp/omni/ff /tmp/omni/ff-tk /tmp/omni/tb
   unzip -q -o <firefox dir>/browser/omni.ja -d /tmp/omni/ff
   unzip -q -o <firefox dir>/omni.ja -d /tmp/omni/ff-tk
   unzip -q -o <thunderbird dir>/omni.ja -d /tmp/omni/tb
   ```
   Useful places: `ff/chrome/browser/skin/classic/browser/` (browser.css, browser-colors.css,
   urlbar-searchbar.css, tabbrowser/tabs.css), `ff-tk/chrome/toolkit/skin/classic/global/`
   (popup.css, menu.css, design-system/), `tb/chrome/classic/skin/classic/messenger/` (layout.css,
   shared/variables.css, about3Pane.css, folderPane.css, primaryToolbar.css) and the markup in
   `tb/chrome/messenger/content/messenger/` (messenger.xhtml, about3Pane.xhtml).
   For each selector or variable in our CSS, check that it still exists:
   `grep -rn -- '--tab-background-color-selected' /tmp/omni/ff`. If you have the previous version
   unpacked too, `diff -r` of the skin directories shows renamed tokens quickly.
4. **Fix** the selectors and tokens. Keep the structure and comments of the files. When a part moved
   into shadow DOM, check whether it exposes `::part()` or CSS variables; if neither, list it under
   "Not covered yet" in `README.md` instead of forcing it.
5. **Screenshots after**, same views, both palettes. Compare with the "before" images and `docs/`.
6. **Update** the "Tested with" table in `README.md`, and replace an image in `docs/` if the look of
   that view changed on purpose. Commit with a message that names the version and what moved.

## Checklist of views

Firefox (`tools/shot.sh firefox OUT URL`, `ACTIONS` runs before the screenshot):

| View | How |
|---|---|
| tab strip, tool bar, address field | `https://example.org` |
| several tabs | open two more URLs: `ACTIONS='xdotool key ctrl+t; sleep 1'` |
| app menu (hamburger) | `ACTIONS='xdotool mousemove 1127 63 click 1; sleep 2'` (position depends on width) |
| menu bar and a menu, active item | `ACTIONS='xdotool mousemove 400 300 click 1; xdotool key alt+f; sleep 1.5; xdotool key Down Down; sleep 0.7'` |
| address field results | `ACTIONS='xdotool mousemove 500 63 click 1; xdotool type --delay 80 wiki; sleep 2'` |
| results with a URL row | load a page, load another one, then type part of the first: `ACTIONS='xdotool key ctrl+l; xdotool type --delay 50 https://www.iana.org/help/example-domains; xdotool key Return; sleep 5; xdotool key ctrl+l; xdotool type --delay 50 https://example.org/; xdotool key Return; sleep 4; xdotool key ctrl+l; xdotool type --delay 80 iana; sleep 2.5'` (open tabs show "Switch to Tab" instead of the URL) |
| find bar | `ACTIONS='xdotool key ctrl+f; sleep 1'` |
| bookmarks tool bar | `ACTIONS='xdotool key ctrl+shift+b; sleep 1'` |
| scroll bars | a long local page that scrolls both ways and has a box with `overflow: auto; scrollbar-width: thin` |

Thunderbird (`tools/shot.sh thunderbird OUT`; the script creates Local Folders with six messages;
`WAIT=18` gives it time to start):

| View | How |
|---|---|
| spaces bar, tool bar, folder list, message list | `ACTIONS='xdotool mousemove 150 140 click 1; sleep 2'` (selects the Inbox) |
| account overview page | default start view |
| menu bar and a menu | `ACTIONS='xdotool key alt+f; sleep 1.5; xdotool key Down; sleep 0.7'` |
| app menu | click the ≡ button at the top right |

Context menus do not open with `xdotool click 3` in Xvfb without a window manager. Menus from the menu
bar are the same `menupopup` element and show the same rules.

## Pitfalls already found

- Scroll bars are drawn by Firefox's non-native theme. Shape and width come only from preferences
  (`common/prefs.js`, names under `widget.non-native-theme.*` and `widget.gtk.overlay-scrollbars.*`;
  list them with `strings libxul.so | grep non-native-theme`), colors only from `scrollbar-color`.
  The arrow buttons of the GTK style appear only if the GTK theme has steppers: test with
  `GTK_THEME=Schiefer XDG_DATA_HOME=<dir with themes/Schiefer> tools/shot.sh ...`.
- The URLs in the address field results use `--link-color`, the selected row
  `--urlbarview-text-color-selected`. Both are set in `firefox/chrome.css` (`.urlbarView`).
- Thunderbird draws many button icons with `background-image`. Never set `background-image: none` on
  buttons in general.
- Popups: the visible box is `menupopup::part(content)` / `panel::part(content)`, not the element itself.
- The Firefox menu bar marks the open menu with `border-bottom-color: AccentColor` (toolkit `menu.css`).
- Thunderbird defines its layout tokens on `:host, :root`. Our `:root` overrides do not reach inside
  shadow roots; such components keep Mozilla's colors.
- Firefox takes its system colors from its own defaults, not from the GTK theme, so the colors must come
  from `schiefer-colors.css`.
- In the test container the content sandbox cannot start; `shot.sh` turns it off, which shows a warning
  bar in Firefox. It does not appear on a normal system.
- `userChrome.css` reaches chrome documents inside the main window too (Thunderbird's `about:3pane`,
  `about:message`, the account overview). Web pages need `userContent.css`.
