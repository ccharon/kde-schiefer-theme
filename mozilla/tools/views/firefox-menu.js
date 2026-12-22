// SPDX-License-Identifier: GPL-2.0-or-later
// menu bar with the View menu open (cascade arrows, check box)
d.documentElement.removeAttribute("remotecontrol"); w.maximize();
d.getElementById("toolbar-menubar").setAttribute("autohide", "false");
//---
//sleep 3
//---
d.getElementById("view-menu").open = true;
//---
//sleep 1.5
