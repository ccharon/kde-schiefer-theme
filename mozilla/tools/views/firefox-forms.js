// SPDX-License-Identifier: GPL-2.0-or-later
// web form controls (forms.css), bookmarks tool bar, find bar
d.documentElement.removeAttribute("remotecontrol"); w.maximize();
w.setToolbarVisibility(d.getElementById("PersonalToolbar"), true);
// as a data: URL, so the address field shows no local path
IOUtils.readUTF8("@VIEWS@/forms.html").then(html => w.gBrowser.selectedBrowser.loadURI(
  Services.io.newURI("data:text/html;charset=utf-8," + encodeURIComponent(html.replace(/^<!--.*-->\n/, ""))),
  {triggeringPrincipal: Services.scriptSecurityManager.getSystemPrincipal()}));
//---
//sleep 4
//---
w.gBrowser.getFindBar().then(f => f.open());
//---
//sleep 2
