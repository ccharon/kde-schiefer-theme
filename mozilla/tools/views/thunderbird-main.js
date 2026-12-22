// SPDX-License-Identifier: GPL-2.0-or-later
// folder list, message list and a message
w.maximize();
//---
//sleep 5
//---
const {MailServices} = ChromeUtils.importESModule("resource:///modules/MailServices.sys.mjs");
const about3Pane = w.gTabmail.currentAbout3Pane;
about3Pane.displayFolder(MailServices.accounts.localFoldersServer.rootFolder.getChildNamed("Inbox"));
//---
//sleep 3
//---
w.gTabmail.currentAbout3Pane.threadTree.selectedIndex = 1;
//---
//sleep 3
