// SPDX-License-Identifier: GPL-2.0-or-later
// address field results with history rows; the third row under the pointer
d.documentElement.removeAttribute("remotecontrol"); w.maximize();
const {PlacesUtils} = ChromeUtils.importESModule("resource://gre/modules/PlacesUtils.sys.mjs");
PlacesUtils.history.insertMany([["https://www.wikipedia.org/", "Wikipedia"], ["https://wiki.gentoo.org/wiki/Main_Page", "Gentoo Wiki"],
  ["https://en.wikipedia.org/wiki/Common_Desktop_Environment", "Common Desktop Environment - Wikipedia"], ["https://wiki.archlinux.org/", "ArchWiki"]]
  .map(([url, title]) => ({url, title, visits: [{date: new Date()}]})));
//---
//sleep 3
//---
w.gURLBar.focus(); w.gURLBar.search("wiki");
//---
//sleep 2.5
//---
const rows = [...d.querySelectorAll(".urlbarView-row")].filter(r => !r.hidden);
if (rows[2]) InspectorUtils.addPseudoClassLock(rows[2], ":hover");
//---
//sleep 1
