# CDE pixmaps

Unchanged copies of front panel icons from the CDE source code, used by the console
(`org.kde.schiefer.console`) and the drawer (`org.kde.schiefer.drawer`):

| File | Use |
|---|---|
| `Fplock.s.pm` | lock button |
| `Fplite.s.pm`, `FpliteY.s.pm` | busy lamp, off and lit |
| `Fpexit.s.pm` | EXIT button |
| `Fpdropz.m.pm` | drop field "Install Icon" in the drawer |

Source: `cde/programs/icons/` in https://sourceforge.net/p/cdesktopenv/code/ , commit `3a6ae90e` (`Fpdropz.m.pm`: `0eec8558`).

License: LGPL-2.0-or-later (CDE), see `LICENSES/LGPL-2.0.txt`. The copyright notices of HP, IBM, Sun
and USL in the files stay in place.

`CdePixmap` (`../cdepixmap.cpp`) draws them: the symbolic colors `background`, `topShadowColor`,
`bottomShadowColor` and `selectColor` become the Motif colors of the panel color, all others keep the
color from the file. Each pixel becomes round(dpr) device pixels.
