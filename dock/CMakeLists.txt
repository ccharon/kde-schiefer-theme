# Schiefer dock: Plasma widgets in the style of the CDE front panel
cmake_minimum_required(VERSION 3.22)
include(${CMAKE_CURRENT_SOURCE_DIR}/../common/schiefer.cmake)
project(schiefer-dock VERSION ${SCHIEFER_VERSION})

set(QT_MIN_VERSION 6.6)
set(KF_MIN_VERSION 6.0)
find_package(ECM ${KF_MIN_VERSION} REQUIRED NO_MODULE)
set(CMAKE_MODULE_PATH ${ECM_MODULE_PATH})

include(KDEInstallDirs)
include(KDECMakeSettings)
include(KDECompilerSettings NO_POLICY_SCOPE)

find_package(Qt6 ${QT_MIN_VERSION} REQUIRED COMPONENTS Core Gui Qml Quick DBus Widgets)
find_package(KF6 ${KF_MIN_VERSION} REQUIRED COMPONENTS CoreAddons GuiAddons KIO Notifications Service I18n Config)
find_package(KF6KirigamiPlatform ${KF_MIN_VERSION} REQUIRED)
find_package(Plasma REQUIRED)
find_package(PlasmaQuick REQUIRED)
# face controller and sensor faces of the performance meter drawer
find_package(KSysGuard REQUIRED)

# QML and C++ shared by the applets; ecm_target_qml_sources serves each QML file under its bare name
set(DOCK_COMMON ${CMAKE_CURRENT_SOURCE_DIR}/common)
include_directories(${DOCK_COMMON})

add_subdirectory(drawer)
add_subdirectory(console)
add_subdirectory(iconbox)
add_subdirectory(tiles)
add_subdirectory(endcap)

ki18n_install(po)

# Panel layout as Plasma layout template: loaded by the Schiefer global theme
# ("Desktop and window layout") and listed under "Add Panel"
install(FILES layout-template/metadata.json DESTINATION ${KDE_INSTALL_DATADIR}/plasma/layout-templates/org.kde.schiefer.dock)
install(FILES layout.js DESTINATION ${KDE_INSTALL_DATADIR}/plasma/layout-templates/org.kde.schiefer.dock/contents)
