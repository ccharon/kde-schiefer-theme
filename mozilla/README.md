# Schiefer for Firefox and Thunderbird

`userChrome.css` and `userContent.css` in Motif/CDE style, with the colors of the active Schiefer palette.
Turned on in **System Settings > Colors & Themes > Schiefer > Colors**; the settings module copies the files into
the profiles and keeps the colors in step with the palette (see the main `README.md`, section Configuration).

![Firefox with the View menu open](docs/firefox-menu.png)

## What it changes

Both applications:

- colors from the active Schiefer palette, by CDE color set: 4 text fields and lists, 5 main window,
  6 menus and dialogs, 8 front panel
- Motif edges (light top left, dark bottom right) on tool bars, buttons, fields and popups, 1 or 2 px as set
  for the Qt style
- square corners everywhere
- menus and popups in color set 6 with a raised edge; the item under the pointer is drawn etched in,
  as with CDE's EtchedInMenu; submenus get the bevelled Motif cascade arrow
- separators as an etched line, the open menu bar entry raised
- push buttons raised, pressed sunken; the default button with the sunken Motif ring around it; tool bar
  buttons flat and raised under the pointer
- check boxes sunken, set in the select color with a check mark; radio buttons round (or a diamond, as set
  for the Qt style), set in the radio color of the Qt style; option menus with the raised Motif bar
- text fields and lists sunken in color set 4, selection in the palette's selection color
- keyboard focus as a 1 px line in the focus color of the Qt style
- notification bars as raised bars in set 6

Controls without a Motif model: toggle switches become check boxes, segmented buttons a row of toggle
buttons (the chosen one sunken), cards and the calendar's month overview etched-in or sunken frames.

Firefox: tab strip as a Motif notebook (unselected tabs in the select color, the selected tab joined to
the tool bar), address and search field sunken, results list as a set 6 popup with square rows, the search
engine switcher as an option menu, the "..." result buttons and "Press tab to select" chips as small push
buttons.

Thunderbird: spaces bar in the front panel color (set 8), folder and message list as sunken lists,
pane headers and the message header as raised bars, also the in-window pages such as the account
overview; calendar view switcher and month overview.

The applications' own pages (Firefox settings and add-ons, Thunderbird settings and address book, see
`common/pages.css` for the list) take the palette through Mozilla's design tokens and get the same controls.

Web pages and mails (option "Web pages", on by default): buttons, fields, lists, option menus, check boxes,
radio buttons, scales and progress bars that the page leaves to the browser. These rules carry no
`!important`, so a page's own styling wins. Edges are borders and faces backgrounds, so a page that sets
its own border or background replaces them whole. One exception: a drop-down list whose page sets only
colors and padding keeps the Motif bar, which may then overlap the text.

![Form controls of a web page](docs/firefox-forms.png)

![Thunderbird](docs/thunderbird.png)

Scroll bars (both applications, also on web pages and in mail bodies): always visible when there is
something to scroll, as wide as in the Schiefer Qt style (13 px, 15 px with 2 px edges), square thumb, arrow buttons at both ends
(the arrows come from the GTK theme, so they need the Schiefer GTK theme). Pages that ask for thin or
hidden scroll bars get normal ones. Firefox draws them itself and takes only two colors, so there are
no bevels: the thumb is the dark edge color of the window, the trough its select color, which keeps
the thumb clearly set off.

Sizes and spacing stay as Mozilla made them. The edges are drawn with `inset` box shadows, which take
no space; check marks, arrows and option menu bars are stacked gradients, which take their colors from the
palette variables.

## Not covered yet

- notification bars of Firefox inside shadow DOM (`moz-message-bar`): colors only
- bevels on scroll bars (Firefox takes only two colors for them)
- web form controls drawn by Firefox itself: spin buttons of number fields, the date picker button
- drop-down lists styled only partly by the page (see above)
- Firefox's own pages not listed in `common/pages.css` (for example `about:newtab`)

## Tested with

| Application | Version | Palettes |
|---|---|---|
| Firefox ESR | 153.9 | Schiefer, Broica (address field results), 1 and 2 px edges, diamond |
| Thunderbird ESR | 153.9 | Schiefer |

Written for the ESR 153 line. A new major version may move or rename parts of the user interface;
`AGENTS.md` describes how to adapt the CSS.

## Files

| Path | Content |
|---|---|
| `common/motif.css` | rules shared by both applications (menus, popups, buttons, fields, lists, indicators) |
| `common/bevels.css` | the edge shadows `--m-raised`, `--m-sunken` (also `-6`) and `--m-default`, for chrome and pages |
| `common/pages.css` | the applications' own pages: design tokens and controls |
| `common/forms.css` | form controls of web pages and mails; installed as a comment when the option is off |
| `common/diamond.css` | radio buttons as diamonds; installed as a comment when the option is off |
| `common/scrollbars.css` | scroll bar colors for windows and pages |
| `common/prefs.js` | preferences written to `user.js` (style sheets on, scroll bars) |
| `firefox/chrome.css`, `thunderbird/chrome.css` | `userChrome.css` of one application |
| `firefox/content.css`, `thunderbird/content.css` | `userContent.css` for pages |
| `tools/shot-wayland.sh` | screenshot with a throwaway profile in an isolated KWin session, views from `tools/views/` |
| `tools/marionette.py` | runs a view script in the application's chrome, for `shot-wayland.sh` |
| `tools/shot.sh` | screenshot with a throwaway profile in Xvfb (needs Xvfb and xdotool) |
| `tools/make_colors.py` | `schiefer-colors.css` from a color scheme, for the screenshot tools; the settings module has its own copy of the code |
| `AGENTS.md` | instructions for an AI agent that adapts the CSS to a new Firefox or Thunderbird |

`schiefer-colors.css` defines `--cde-{bg,fg,ts,bs,sel}-N` for the CDE color sets 1 to 8,
`--cde-highlight-{bg,fg}`, `--cde-focus` and `--cde-radio` (as the Qt style) and `--m-edge` (1 or 2 px). The CSS
takes every color from there.
