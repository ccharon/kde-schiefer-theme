# Schiefer settings: System Settings module, kded module, KAuth helper and the login refresh of the lock screen
cmake_minimum_required(VERSION 3.22)
include(${CMAKE_CURRENT_SOURCE_DIR}/../common/schiefer.cmake)
project(schiefer-settings VERSION ${SCHIEFER_VERSION})

set(QT_MIN_VERSION 6.6)
set(KF_MIN_VERSION 6.0)
find_package(ECM ${KF_MIN_VERSION} REQUIRED NO_MODULE)
set(CMAKE_MODULE_PATH ${ECM_MODULE_PATH})

include(KDEInstallDirs)
include(KDECMakeSettings)
include(KDECompilerSettings NO_POLICY_SCOPE)

find_package(Qt6 ${QT_MIN_VERSION} REQUIRED COMPONENTS Core Gui DBus Qml Quick)
find_package(KF6 ${KF_MIN_VERSION} REQUIRED COMPONENTS Auth Config CoreAddons DBusAddons I18n KCMUtils)

kde_enable_exceptions()
add_definitions(-DTRANSLATION_DOMAIN=\"kcm_schiefer\")

include_directories(${CMAKE_CURRENT_SOURCE_DIR}/lib)

# prefix of the system paths, set only by the tests
set(SCHIEFER_ROOT "" CACHE STRING "Prefix of /etc, /usr and /var for tests")
mark_as_advanced(SCHIEFER_ROOT)

# all the root helper needs
add_library(schieferpalettes STATIC lib/base.cpp lib/palettes.cpp)
set_target_properties(schieferpalettes PROPERTIES POSITION_INDEPENDENT_CODE ON)
target_compile_definitions(schieferpalettes PRIVATE SCHIEFER_ROOT="${SCHIEFER_ROOT}")
target_link_libraries(schieferpalettes PUBLIC Qt6::Core Qt6::Gui KF6::ConfigCore KF6::I18n)

add_library(schiefersettings STATIC lib/gtk.cpp lib/lockscreen.cpp lib/mozilla.cpp lib/options.cpp lib/session.cpp)
set_target_properties(schiefersettings PROPERTIES POSITION_INDEPENDENT_CODE ON)
target_link_libraries(schiefersettings PUBLIC schieferpalettes Qt6::DBus)

# System Settings > Colors & Themes > Schiefer
add_subdirectory(kcm)

kcoreaddons_add_plugin(kded_schiefer SOURCES kded/schieferkded.cpp INSTALL_NAMESPACE "kf6/kded")
target_link_libraries(kded_schiefer PRIVATE schiefersettings KF6::DBusAddons KF6::CoreAddons)

add_executable(schieferhelper auth/schieferhelper.cpp)
target_link_libraries(schieferhelper PRIVATE schieferpalettes KF6::AuthCore)
install(TARGETS schieferhelper DESTINATION ${KAUTH_HELPER_INSTALL_DIR})
kauth_install_helper_files(schieferhelper org.kde.schiefer.system root)
kauth_install_actions(org.kde.schiefer.system auth/org.kde.schiefer.system.actions)

add_executable(schiefer-lockscreen-refresh session/lockscreen-refresh.cpp)
target_link_libraries(schiefer-lockscreen-refresh PRIVATE schiefersettings)
install(TARGETS schiefer-lockscreen-refresh DESTINATION ${KDE_INSTALL_LIBEXECDIR})
configure_file(session/schiefer-lockscreen.sh.in ${CMAKE_CURRENT_BINARY_DIR}/schiefer-lockscreen.sh @ONLY)
install(FILES ${CMAKE_CURRENT_BINARY_DIR}/schiefer-lockscreen.sh DESTINATION ${KDE_INSTALL_SYSCONFDIR}/xdg/plasma-workspace/env)

ki18n_install(po)
