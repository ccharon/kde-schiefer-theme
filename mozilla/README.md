# Schiefer for Firefox and Thunderbird

`userChrome.css` and `userContent.css` in Motif/CDE style, with the colors of the active Schiefer palette.
Turned on in **System Settings > Colors & Themes > Schiefer > Colors**; the settings module copies the files into
the profiles and keeps the colors in step with the palette (see the main `README.md`, section Configuration).

![Firefox with the File menu open](docs/firefox-menu.png)

## What it changes

Both applications:

- colors from the active Schiefer palette, by CDE color set: 4 text fields and lists, 5 main window,
  6 menus and dialogs, 8 front panel
- 1 px Motif edges (light top left, dark bottom right) on tool bars, buttons, fields and popups
- square corners everywhere
- menus and popups in color set 6 with a raised edge; the item under the pointer is drawn etched in,
  as with CDE's EtchedInMenu
- separators as an etched line, the open menu bar entry raised
- push buttons raised, pressed sunken; tool bar buttons flat and raised under the pointer
- text fields and lists sunken in color set 4, selection in the palette's selection color

Firefox: tab strip as a Motif notebook (unselected tabs in the select color, the selected tab joined to
the tool bar), address and search field sunken, results list as a set 6 popup.

Thunderbird: spaces bar in the front panel color (set 8), folder and message list as sunken lists,
pane headers and the message header as raised bars, also the in-window pages such as the account
overview.

![Thunderbird](docs/thunderbird.png)

Scroll bars (both applications, also on web pages and in mail bodies): always visible when there is
something to scroll, 21 px wide like the Schiefer Qt style, square thumb, arrow buttons at both ends
(the arrows come from the GTK theme, so they need the Schiefer GTK theme). Pages that ask for thin or
hidden scroll bars get normal ones. Firefox draws them itself and takes only two colors, so there are
no bevels: the thumb is the dark edge color of the window, the trough its select color, which keeps
the thumb clearly set off.

Sizes and spacing stay as Mozilla made them. The edges are drawn with `inset` box shadows, which take
no space.

## Not covered yet

- web pages and internal pages of Firefox (`about:preferences`, `about:addons`): only the scroll bars
- parts inside shadow DOM that `userChrome.css` cannot reach, for example the notification bars of
  Firefox (`moz-message-bar`)
- bevels on scroll bars (Firefox takes only two colors for them)
- message compose window, calendar and address book of Thunderbird: only what the shared rules give

## Tested with

| Application | Version | Palettes |
|---|---|---|
| Firefox ESR | 153.5 | Schiefer, Broica (address field results) |
| Thunderbird ESR | 153.7 | Schiefer |

Written for the ESR 153 line. A new major version may move or rename parts of the user interface;
`AGENTS.md` describes how to adapt the CSS.

## Files

| Path | Content |
|---|---|
| `common/motif.css` | rules shared by both applications (menus, popups, buttons, fields, lists) |
| `common/scrollbars.css` | scroll bar colors for windows and pages |
| `common/prefs.js` | preferences written to `user.js` (style sheets on, scroll bars) |
| `firefox/chrome.css`, `thunderbird/chrome.css` | `userChrome.css` of one application |
| `firefox/content.css`, `thunderbird/content.css` | `userContent.css` for pages (scroll bars so far) |
| `tools/shot.sh` | screenshot with a throwaway profile in Xvfb, for testing |
| `tools/make_colors.py` | `schiefer-colors.css` from a color scheme, for `shot.sh`; the settings module has its own copy of the code |
| `AGENTS.md` | instructions for an AI agent that adapts the CSS to a new Firefox or Thunderbird |

`schiefer-colors.css` defines `--cde-{bg,fg,ts,bs,sel}-N` for the CDE color sets 1 to 8 and
`--cde-highlight-{bg,fg}`. The CSS takes every color from there.
