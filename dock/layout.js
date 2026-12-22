// SPDX-License-Identifier: GPL-2.0-or-later
// Schiefer dock: create a sample front panel (Plasma script for evaluateScript)
// Removes existing panels at the bottom, left and right and rebuilds them:
// dock at the bottom, control panel with status tiles and icon box at the top left.
function app(id) { return "applications:" + id + ".desktop"; }
function exists(id) { return applicationExists(id + ".desktop"); }
function pick() { for (var i = 0; i < arguments.length; ++i) if (exists(arguments[i])) return app(arguments[i]); return ""; }
function only() { var r = []; for (var i = 0; i < arguments.length; ++i) if (exists(arguments[i])) r.push(app(arguments[i])); return r; }

// Remember the settings of all widgets of the types in keepTypes so a rebuild keeps them:
// per type all instances in order (new widgets of the same type get them back in order).
// Drawers are matched by their title instead (by the "face" view for an empty title);
// without a matching old drawer this script's defaults apply.
var kept = {};
var keptDrawers = [];
var DRAWER = "org.kde.schiefer.drawer";
var keepTypes = ["org.kde.schiefer.tiles", "org.kde.plasma.systemtray", "org.kde.schiefer.iconbox", "org.kde.schiefer.console", DRAWER];
function readGroup(w, group) {
    w.currentConfigGroup = group;
    var cfg = {};
    w.configKeys.forEach(function (k) { cfg[k] = w.readConfig(k); });
    return cfg;
}
// a config group with all its subgroups: [{ group: path, cfg }]
function readTree(w, group) {
    var tree = [{ group: group, cfg: readGroup(w, group) }];
    // copied: configGroups follows the current group
    Array.prototype.slice.call(w.configGroups).forEach(function (g) { tree = tree.concat(readTree(w, group.concat([g]))); });
    return tree;
}
panels().forEach(function (p) {
    if (["bottom", "left", "right"].indexOf(p.location) < 0) return;
    p.widgets().forEach(function (w) {
        if (keepTypes.indexOf(w.type) < 0) return;
        var cfg = readGroup(w, ["General"]);
        if (w.type == DRAWER) {
            keptDrawers.push({ general: cfg, meter: readTree(w, ["Meter"]) });
        } else {
            if (!kept[w.type]) kept[w.type] = [];
            kept[w.type].push({ location: p.location, cfg: cfg });
        }
    });
});
function apply(w, cfg, group) {
    w.currentConfigGroup = group || ["General"];
    for (var k in cfg) w.writeConfig(k, cfg[k]);
}
// skip: { location, keys }: keys dropped when the old widget sat in a panel at another edge
function restore(w, skip) {
    var q = kept[w.type];
    if (!q || !q.length) return w;
    var old = q.shift();
    if (skip && old.location != skip.location) skip.keys.forEach(function (k) { delete old.cfg[k]; });
    apply(w, old.cfg);
    return w;
}
// find the old drawer for title/view and remove it from the list; null if none matches
// drawer titles in the session language (the scripting engine has no i18n); a kept drawer
// matches its title in either language
var german = typeof languageId != "undefined" && String(languageId).indexOf("de") == 0;
function T(de, en) { return { text: german ? de : en, all: [de, en] }; }

function takeDrawer(face, title) {
    for (var i = 0; i < keptDrawers.length; ++i) {
        var c = keptDrawers[i].general;
        var t = c.title ? String(c.title) : "";
        var f = c.face ? String(c.face) : "launcher";
        if (title ? title.all.indexOf(t) >= 0 : (t == "" && f == face)) return keptDrawers.splice(i, 1)[0];
    }
    return null;
}

panels().forEach(function (p) { if (["bottom", "left", "right"].indexOf(p.location) >= 0) p.remove(); });

var panel = new Panel;
panel.location = "bottom";
// 80 px holds the console's 74 px CDE box plus the panel edges; larger fonts get more room
panel.height = Math.max(80, Math.round(gridUnit * 4));
panel.floating = false;
panel.alignment = "center";
panel.lengthMode = "fit";
panel.hiding = "none";

// purely decorative end pieces on the left and right as on the CDE front panel
function endcap(side) {
    var w = panel.addWidget("org.kde.schiefer.endcap");
    w.currentConfigGroup = ["General"];
    w.writeConfig("side", side);
}

function drawer(face, main, list, title) {
    var w = panel.addWidget("org.kde.schiefer.drawer");
    w.currentConfigGroup = ["General"];
    w.writeConfig("face", face);
    if (main) w.writeConfig("mainUrl", main);
    list = list.filter(function (u) { return u != main; });
    if (list.length) w.writeConfig("drawerUrls", list);
    if (title) w.writeConfig("title", title.text);
    var old = takeDrawer(face, title);
    if (old) {
        // sensors, face and colors of the performance meter
        old.meter.forEach(function (m) { apply(w, m.cfg, m.group); });
        apply(w, old.general);
    }
    // a kept launcher drawer for trash:/ becomes the trash view
    if (face == "trash" && String(w.readConfig("mainUrl", "")) == "trash:/") {
        w.writeConfig("face", "trash");
        w.writeConfig("mainUrl", "");
    }
    // the main launcher is never listed again in its own drawer, a kept one included
    var mainUrl = String(w.readConfig("mainUrl", ""));
    var urls = w.readConfig("drawerUrls", []);
    if (typeof urls == "string") urls = urls ? urls.split(",") : [];
    var rest = urls.filter(function (u) { return String(u) != mainUrl; });
    if (mainUrl && rest.length != urls.length) w.writeConfig("drawerUrls", rest);
    return w;
}

endcap("left");
drawer("clock", pick("org.kde.kclock"), only("org.kde.kclock"), T("Uhr", "Clock"));
drawer("date", pick("org.kde.merkuro.calendar", "org.kde.korganizer"), only("org.kde.merkuro.calendar", "org.kde.korganizer", "org.kde.kcalc"), T("Kalender", "Calendar"));
// folder drawer: contents of the desktop folder
var desk = drawer("folder", "", [], null);
if (!desk.readConfig("folderUrl")) desk.writeConfig("folderUrl", "file://" + encodeURI(userDataPath("desktop")).replace(/[#?]/g, encodeURIComponent));
drawer("launcher", pick("org.kde.konsole"), only("org.kde.spectacle", "org.kde.plasma-systemmonitor"), T("Werkzeuge", "Tools"));
drawer("launcher", pick("org.kde.dolphin"), only("org.kde.krusader", "org.kde.kfind", "org.kde.ark", "org.kde.filelight"), T("Dateien", "Files"));
drawer("launcher", pick("systemsettings", "kdesystemsettings"), only("org.kde.kinfocenter", "org.kde.plasma-systemmonitor", "org.kde.discover", "org.kde.kmenuedit"), T("Einstellungen", "Settings"));

restore(panel.addWidget("org.kde.schiefer.console"));

// six drawers on each side
drawer("launcher", pick("openttd", "org.openttd.OpenTTD", "org.kde.kpat", "org.kde.ksudoku"), only("org.scummvm.scummvm", "openxcom", "org.wesnoth.Wesnoth", "supertuxkart", "org.kde.kpat", "org.kde.ksudoku", "org.kde.kmines"), T("Spiele", "Games"));
drawer("launcher", pick("firefox", "firefox-esr", "org.mozilla.firefox", "chromium-browser-chromium"), only("thunderbird", "thunderbird-esr", "org.mozilla.Thunderbird", "org.kde.kget"), T("Netz", "Web"));
drawer("launcher", pick("org.kde.kate", "org.kde.kwrite"), only("org.kde.kwrite", "org.kde.okular", "org.kde.kcharselect", "org.kde.kdiff3"), T("Texte", "Text"));
drawer("launcher", pick("org.kde.gwenview", "org.kde.haruna", "org.kde.elisa"), only("org.kde.haruna", "org.kde.elisa", "org.fooyin.fooyin", "gimp", "org.kde.krita"), T("Medien", "Media"));
// performance meter: the drawer holds the full System Monitor
drawer("meter", "", only("org.kde.plasma-systemmonitor"), T("Leistungsmonitor", "Performance Meter"));
drawer("trash", "", [], T("Papierkorb", "Trash"));
endcap("right");

// control panel at the top left: hidden system tray (hosts the tile entries), tiles, icon box
var box = new Panel;
box.location = "left";
box.height = Math.round(gridUnit * 11.5);
box.floating = false;
box.alignment = "left";
// "custom" instead of "fit": with "fit" a panel never gets shorter than its thickness (panelview.cpp),
// and tiles plus a short icon box are shorter than that
box.lengthMode = "custom";
box.maximumLength = screenGeometry(box.screen).height;
box.minimumLength = Math.round(gridUnit * 3);
box.hiding = "dodgewindows";
restore(box.addWidget("org.kde.plasma.systemtray"));
var tiles = box.addWidget("org.kde.schiefer.tiles");
apply(tiles, { columns: 6 });
// grid settings from a panel at another edge do not fit across this one
restore(tiles, { location: box.location, keys: ["columns", "rows", "tileSize"] });
var icons = box.addWidget("org.kde.schiefer.iconbox");
apply(icons, { showTitle: false });
restore(icons);
