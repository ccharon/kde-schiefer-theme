# Copyright 2026 Schiefer authors
# Distributed under the terms of the GNU General Public License v2
EAPI=8

PYTHON_COMPAT=( python3_{11..14} )
inherit multiprocessing optfeature python-any-r1

DESCRIPTION="Schiefer color schemes, Plasma and GTK themes, cursors, wallpaper and more"
HOMEPAGE="https://github.com/ccharon/kde-schiefer-theme"
SRC_URI="https://github.com/ccharon/kde-schiefer-theme/releases/download/v${PV}/schiefer-${PV}.tar.xz"
S="${WORKDIR}/schiefer-${PV}"

LICENSE="GPL-2+ LGPL-2.1+"
SLOT="0"
KEYWORDS="amd64 arm64"
RESTRICT="test"

# The GTK theme imports Breeze GTK and only overrides the drawing
# breeze: the cursor theme inherits breeze_cursors
RDEPEND="
	kde-plasma/breeze
	kde-plasma/breeze-gtk
"
BDEPEND="
	${PYTHON_DEPS}
	$(python_gen_any_dep 'dev-python/pillow[${PYTHON_USEDEP}]')
"

python_check_deps() {
	python_has_version "dev-python/pillow[${PYTHON_USEDEP}]"
}

src_compile() {
	"${EPYTHON}" plasma/make_plasma_theme.py "${WORKDIR}/plasma/schiefer" || die
	rm -f "${WORKDIR}/plasma/schiefer/.schiefer-generated" || die
	"${EPYTHON}" wallpaper/make_wallpaper_package.py "${WORKDIR}/wallpaper/Schiefer" || die
	# cursors (pure Python): XCursor 24-96 px + SVG for Wayland; --verify reads the result back
	"${EPYTHON}" cursors/make_cursors.py --out "${WORKDIR}/cursors" --verify -j "$(makeopts_jobs)" || die
}

src_install() {
	# palettes Schiefer, Broica, Sandstein, Jade, Granit, Basalt (switch in System Settings > Colors & Themes > Schiefer)
	insinto /usr/share/color-schemes
	doins colors/*.colors

	insinto /usr/share/plasma/desktoptheme
	doins -r "${WORKDIR}/plasma/schiefer"

	insinto /usr/share/themes
	doins -r gtk/Schiefer

	insinto /usr/share/icons
	doins -r "${WORKDIR}/cursors/Schiefer"

	# window switcher (Alt+Tab); kwin/tabbox is searched by both KWin Wayland and X11
	insinto /usr/share/kwin/tabbox
	doins -r kwin/tabbox/schiefer

	insinto /usr/share/wallpapers
	doins -r "${WORKDIR}/wallpaper/Schiefer"

	# patterns and a script for pixel-exact wallpapers at any resolution
	insinto /usr/share/schiefer/wallpaper
	doins -r wallpaper/tiles
	exeinto /usr/share/schiefer/wallpaper
	doexe wallpaper/apply.sh
	dosym -r /usr/share/schiefer/wallpaper/apply.sh /usr/bin/schiefer-wallpaper

	# Konsole color schemes and profiles, Midnight Commander skin (the profiles select it via MC_SKIN)
	insinto /usr/share/konsole
	doins konsole/Schiefer{,Broica}.{colorscheme,profile}
	insinto /usr/share/mc/skins
	newins konsole/mc-schiefer.ini schiefer.ini
	# kmscon in the colors of the boot screen, one file per palette; kmscon has no include, the user
	# appends one to /etc/kmscon/kmscon.conf
	insinto /usr/share/schiefer/kmscon
	doins konsole/kmscon/*.conf

	# Firefox and Thunderbird CSS; the settings module copies it into the user's profiles
	insinto /usr/share/schiefer/mozilla
	doins -r mozilla/{common,firefox,thunderbird}
}

pkg_postinst() {
	elog "GTK theme: System Settings > Application Style > GTK Theme > Schiefer"
	elog "Cursors: System Settings > Cursors > Schiefer"
	elog "kmscon: append /usr/share/schiefer/kmscon/<palette>.conf to /etc/kmscon/kmscon.conf"
	elog "Window switcher: System Settings > Window Management > Task Switcher > Schiefer"
	elog "Konsole: Settings > Configure Konsole > Profiles > Schiefer (or Schiefer Broica) > Set as Default,"
	elog "  or only the colors: Edit Profile > Appearance > Color scheme Schiefer or Schiefer Broica"
	elog "Midnight Commander: both profiles set MC_SKIN=schiefer. The skin needs a light terminal"
	elog "  background, so do not set it in ~/.config/mc/ini when mc also runs on kmscon or a VT."
	elog "Firefox and Thunderbird: System Settings > Colors & Themes > Schiefer > Colors"
	elog "Pixel-exact image wallpaper for any resolution: schiefer-wallpaper [pattern]"
	elog "(pattern per virtual desktop: package x11-themes/schiefer-backdrop)"
	optfeature "schiefer-wallpaper" "dev-python/pillow dev-qt/qttools:6[qdbus] kde-plasma/libkscreen"
}
