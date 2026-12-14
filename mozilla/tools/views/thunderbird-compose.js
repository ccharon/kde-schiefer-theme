// compose window (needs the POP identity of shot-wayland.sh)
w.maximize();
//---
//sleep 4
//---
w.goDoCommand("cmd_newMessage");
//---
//sleep 7
//---
Services.wm.getMostRecentWindow("msgcompose")?.maximize();
//---
//sleep 3
