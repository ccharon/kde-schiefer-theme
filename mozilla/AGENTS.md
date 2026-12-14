# Instructions for an AI agent: adapting to a new Firefox or Thunderbird

You maintain CSS that gives Firefox and Thunderbird a Motif/CDE look. Mozilla changes the user
interface between major versions: elements get new IDs, CSS variables are renamed, parts move into
shadow DOM. Your task after such an update is to find what no longer matches and fix it, without
changing the look. Read `README.md` first; it lists what the CSS covers.

## The look (do not change it while adapting)

- Colors only from `schiefer-colors.css` (`--cde-{bg,fg,ts,bs,sel}-N`, `--cde-highlight-{bg,fg}`,
  `--cde-focus`, `--cde-radio`).
  Never write a color value into the CSS. Sets: 4 text fields and lists, 5 main window, 6 menus and
  dialogs, 8 front panel (Thunderbird spaces bar), 1 active title.
- Text uses only foreground colors: `--cde-fg-N` of the surface it stands on, or `--cde-highlight-fg`
  on the selection. Never use a background color (`--cde-bg-N`) as text color, also not for links or
  URLs: in Broica, set 1 is light orange and set 6 light blue, so text in one on the other cannot be
  read. CDE has no link color; links use the text color. Readability must come from contrast in
  lightness, never from hue alone: check every text with the Broica palette as well.
- Edges are `--m-edge` wide (1 or 2 px) and drawn with `box-shadow: inset`, through the variables
  `--m-raised`, `--m-sunken`, `--m-raised-6`, `--m-sunken-6` and `--m-default` from `common/bevels.css`. They
  take no space. Never change Mozilla's sizes, paddings or margins to make room for an edge.
- Indicators (check mark, cascade arrow, option menu bar, diamond) are stacked gradients with the palette
  variables. Do not replace them with SVG images: an image cannot take the colors.
- Raised: light (ts) top and left, dark (bs) bottom and right. Sunken: the other way round.
- Square corners. Menus: set 6, raised frame, the active item sunken (etched in). Push buttons raised,
  pressed sunken in the select color. Tool bar buttons flat, raised under the pointer.
- Rules that override Mozilla need `!important`. User style sheets come before author sheets otherwise.
- Prefer overriding Mozilla's design tokens (CSS variables) over structural selectors. Tokens survive
  more updates.

## Files

- `common/motif.css`: toolkit widgets used by both applications (menupopup, panel, menu bar, buttons,
  text fields, lists, separators, indicators). Change it only for things both applications share.
- `common/bevels.css`: edge shadows, imported by chrome and content.
- `common/pages.css`: the applications' own pages (list of URLs at the top). Thunderbird's main window
  documents (`about:3pane`, `about:message`) must not be on the list: `thunderbird/chrome.css` draws them.
- `common/forms.css`: web form controls, without `!important`. `common/diamond.css`: only variables for
  the radio rules. Both are options; the settings module installs a comment instead when one is off.
- `firefox/chrome.css`, `thunderbird/chrome.css`: one application each.
- `tools/make_colors.py` and `mozillaColors()` in `settings/lib/schiefersettings.cpp`: generate the colors;
  usually unaffected by updates.
- The settings module copies the files into the profiles (`mozillaInstall()` in the same file); usually
  unaffected. A new file in `common/` or an application directory must be added to
  `mozillaInstall()` and to both screenshot tools.
- `tools/shot-wayland.sh`: your test tool. `tools/shot.sh` does the same in Xvfb.

## Workflow

1. **Version.** `firefox --version` / `thunderbird --version`. Note the old version from the
   "Tested with" table in `README.md`.
2. **Screenshots before you change anything.** `tools/shot-wayland.sh` starts the application with a
   throwaway profile in an isolated KWin session (no X server needed), installs the CSS, sets up a view
   through Marionette and saves a screenshot. Take every view in `tools/views/`, with the Schiefer palette
   and with Broica:
   ```bash
   tools/shot-wayland.sh firefox /tmp/ff-urlbar.png tools/views/firefox-urlbar.js
   tools/shot-wayland.sh firefox /tmp/ff-urlbar-broica.png tools/views/firefox-urlbar.js ../colors/SchieferBroica.colors
   DIAMOND=1 THICK=1 tools/shot-wayland.sh firefox /tmp/ff-forms.png tools/views/firefox-forms.js
   PLAIN=1 tools/shot-wayland.sh thunderbird /tmp/tb-plain.png                 # without the CSS
   ```
   A view script is a list of chrome JavaScript steps separated by `//---` lines, with `w` (window) and
   `d` (document); `//sleep N` waits. Errors of a step go to standard error.
   Look at the images and crop or zoom where needed (Python PIL: `Image.crop`, `resize(..., NEAREST)`).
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

| Script in `tools/views/` | Shows |
|---|---|
| `firefox-main.js` | tab strip, tool bar, address field |
| `firefox-urlbar.js` | address field results with history, a row under the pointer, "..." button, chips, engine switcher |
| `firefox-menu.js` | menu bar, View menu: cascade arrows, check box |
| `firefox-appmenu.js` | app menu: subview arrows, zoom buttons |
| `firefox-forms.js` | web form controls (`forms.css`), bookmarks tool bar, find bar |
| `firefox-prefs.js` | settings page (`pages.css`): navigation, cards, buttons, search field |
| `thunderbird-main.js` | spaces bar, folder list, message list, message header |
| `thunderbird-menu.js` | menu bar and the Edit menu over the account overview |
| `thunderbird-settings.js` | settings: categories, check boxes, option menu |
| `thunderbird-addressbook.js` | address book |
| `thunderbird-calendar.js` | calendar: month overview, view switcher, notification bar |
| `thunderbird-compose.js` | compose window |

`InspectorUtils.addPseudoClassLock(element, ":hover")` shows a hover state without a pointer.

## Pitfalls already found

- Scroll bars are drawn by Firefox's non-native theme. Shape and width come only from preferences
  (`common/prefs.js`, names under `widget.non-native-theme.*` and `widget.gtk.overlay-scrollbars.*`;
  list them with `strings libxul.so | grep non-native-theme`), colors only from `scrollbar-color`.
  The arrow buttons of the GTK style appear only if the GTK theme has steppers: test with
  `GTK_THEME=Schiefer XDG_DATA_HOME=<dir with themes/Schiefer> tools/shot-wayland.sh ...`.
- The URLs in the address field results use `--link-color`, the selected row
  `--urlbarview-text-color-selected`. Both are set in `firefox/chrome.css` (`.urlbarView`).
- Thunderbird draws many button icons with `background-image`. Never set `background-image: none` on
  buttons in general.
- Popups: the visible box is `menupopup::part(content)` / `panel::part(content)`, not the element itself.
- The Firefox menu bar marks the open menu with `border-bottom-color: AccentColor` (toolkit `menu.css`).
- Components declare the design tokens again on their `:host`, so a token set on `:root` does not reach
  them. User rules do reach into shadow trees: `pages.css` sets the tokens on `*` with `!important` and
  styles elements inside components directly. `moz-button` draws its face on the inner
  `span.button-background` (attribute `type`), not on the `button` around it (`#main-button`).
- `.urlbarView-row` takes `calc(gutter + --urlbar-inner-border-radius)` as radius, so it stays round with
  the tokens at 0; the rule must set `border-radius: 0` on the rows directly.
- `userContent.css` applies to Thunderbird's `about:3pane` and `about:message` too. Rules for pages must be
  limited with `@-moz-document` to the URLs they are meant for.
- Firefox takes its system colors from its own defaults, not from the GTK theme, so the colors must come
  from `schiefer-colors.css`.
- In a container the content sandbox may not start; `shot.sh` turns it off, which shows a warning bar in
  Firefox. `shot-wayland.sh` keeps the sandbox.
- Chrome JavaScript through Marionette needs `--remote-allow-system-access`; without it the scripts run
  in a sandbox without `Services`.
- `userChrome.css` reaches chrome documents inside the main window too (Thunderbird's `about:3pane`,
  `about:message`, the account overview). Web pages need `userContent.css`.
