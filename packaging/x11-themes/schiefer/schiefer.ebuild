# Copyright 2026 Schiefer authors
# Distributed under the terms of the GNU General Public License v2
EAPI=8

inherit cmake

DESCRIPTION="Schiefer: global theme (splash, logout), lock screen, SDDM login, settings module, meta package"
SRC_URI="https://github.com/ccharon/kde-schiefer-theme/releases/download/v${PV}/schiefer-${PV}.tar.xz"
HOMEPAGE="https://github.com/ccharon/kde-schiefer-theme"
S="${WORKDIR}/schiefer-${PV}"
CMAKE_USE_DIR="${S}/settings"

LICENSE="GPL-2+ LGPL-2+ LGPL-2.1+"
SLOT="0"
KEYWORDS="amd64 arm64"
RESTRICT="test"
IUSE="+backdrop +dock +kde +plymouth +themes"

DEPEND="
	dev-qt/qtbase:6=[dbus,gui]
	dev-qt/qtdeclarative:6
	kde-frameworks/kauth:6[policykit]
	kde-frameworks/kcmutils:6
	kde-frameworks/kconfig:6
	kde-frameworks/kcoreaddons:6
	kde-frameworks/kdbusaddons:6
	kde-frameworks/ki18n:6
"
# The settings module runs plasma-apply-colorscheme/-cursortheme and gsettings, and its pages use Kirigami.
RDEPEND="${DEPEND}
	dev-libs/glib:2
	kde-frameworks/kded:6
	kde-frameworks/kirigami:6
	kde-plasma/plasma-workspace:6
	backdrop? ( ~x11-themes/schiefer-backdrop-${PV} )
	dock? ( ~x11-themes/schiefer-dock-${PV} )
	kde? ( ~x11-themes/schiefer-kde-${PV} )
	plymouth? ( ~x11-themes/schiefer-plymouth-${PV} )
	themes? ( ~x11-themes/schiefer-themes-${PV} )
"
BDEPEND="
	kde-frameworks/extra-cmake-modules:0
	sys-devel/gettext
"

src_prepare() {
	cmake_src_prepare
	# The shared Motif kit is a symlink in the source tree; each package gets a copy
	# because KPackage and SDDM only read inside their own directory.
	local d
	for d in lookandfeel/schiefer.desktop/contents greeter/sddm/schiefer greeter/lockscreen; do
		rm "${S}/${d}/kit" || die
		cp -r "${S}/greeter/kit" "${S}/${d}/kit" || die
	done
}

src_configure() {
	local mycmakeargs=(
		-DKDE_INSTALL_USE_QT_SYS_PATHS=ON
		-DKDE_INSTALL_LIBEXECDIR=libexec
		-DBUILD_TESTING=OFF
	)
	cmake_src_configure
}

src_install() {
	cmake_src_install

	insinto /usr/share/plasma/look-and-feel
	doins -r "${S}"/lookandfeel/schiefer.desktop

	insinto /usr/share/sddm/themes
	doins -r "${S}"/greeter/sddm/schiefer

	insinto /usr/share/schiefer
	doins -r "${S}"/greeter/lockscreen
}

pkg_postinst() {
	elog "Everything at once: System Settings > Global Theme > Schiefer"
	elog "(sets colors, Plasma style, application style, window decoration and wallpaper)."
	elog "Select the GTK theme separately: Application Style > GTK Theme > Schiefer"
	elog
	elog "Motif features, palettes, lock screen and login screen:"
	elog "  System Settings > Colors & Themes > Schiefer"
	elog "  (\"Defaults\" there sets all options to the Schiefer defaults, for example after the global theme)"
	elog
	elog "Login (SDDM, all users):   System Settings > Login Screen (SDDM) > Schiefer"
	elog "  or /etc/sddm.conf.d/...: [Theme] Current=schiefer"
}

pkg_postrm() {
	if [[ -z ${REPLACED_BY_VERSION} ]]; then
		# written by the KAuth helper of the settings module
		rm -f "${EROOT}"/usr/share/sddm/themes/schiefer/theme.conf.user "${EROOT}"/var/lib/schiefer/sddm-backdrop.png
		rmdir "${EROOT}"/usr/share/sddm/themes/schiefer "${EROOT}"/var/lib/schiefer 2>/dev/null
		if [[ -d ${EROOT}/usr/share/sddm/themes/schiefer ]]; then
			elog "${EROOT}/usr/share/sddm/themes/schiefer still holds files (for example a background from the SDDM settings page)."
		fi
		elog "If SDDM used Schiefer, choose another theme ([Theme] Current= in /etc/sddm.conf.d)."
		elog "/etc/schiefer holds the login screen palette and backdrop; remove it if no longer needed."
		elog "If the Schiefer lock screen was turned on, each user still has a copy of the Plasma shell in"
		elog "~/.local/share/plasma/shells/org.kde.plasma.desktop that overrides the system one. Remove it."
		elog "If Firefox or Thunderbird were turned on in the Schiefer settings, their profiles keep chrome/schiefer,"
		elog "the marked lines in userChrome.css, userContent.css and user.js, and schiefer-prefs.js. Turn both"
		elog "off in the Schiefer settings before removing the package, or delete these by hand."
	fi
}
