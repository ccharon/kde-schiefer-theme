# Standalone tests of the settings (not part of the package):
#   cmake -S settings/test -B settings/test/build -G Ninja && cmake --build settings/test/build
#   ctest --test-dir settings/test/build --output-on-failure
# kcmclicktest tests settings/build/bin/plasma/kcms/systemsettings/kcm_schiefer.so, or SCHIEFER_KCM.
# A module configured with -DSCHIEFER_ROOT=<dir> reads <dir>/etc and <dir>/usr/share, which covers the login palette too.
cmake_minimum_required(VERSION 3.16)
project(schiefer-settings-tests)
include(${CMAKE_CURRENT_SOURCE_DIR}/../../common/schiefer.cmake)
set(CMAKE_AUTOMOC ON)
enable_testing()
find_package(Qt6 REQUIRED COMPONENTS Core DBus Gui Qml Quick Test)
find_package(KF6Config REQUIRED)
find_package(KF6CoreAddons REQUIRED)
find_package(KF6I18n REQUIRED)
find_package(KF6KCMUtils REQUIRED)
add_executable(kcmclicktest kcmclicktest.cpp)
target_compile_definitions(kcmclicktest PRIVATE
    SCHIEFER_KCM_DEFAULT="${CMAKE_CURRENT_SOURCE_DIR}/../build/bin/plasma/kcms/systemsettings/kcm_schiefer.so")
target_link_libraries(kcmclicktest Qt6::Gui Qt6::Test Qt6::Qml Qt6::Quick KF6::CoreAddons KF6::KCMUtilsQuick)
add_test(NAME kcmclicktest COMMAND kcmclicktest)

set(LIB ${CMAKE_CURRENT_SOURCE_DIR}/../lib)
add_executable(settingstest settingstest.cpp
    ${LIB}/base.cpp ${LIB}/gtk.cpp ${LIB}/lockscreen.cpp ${LIB}/mozilla.cpp ${LIB}/options.cpp ${LIB}/palettes.cpp ${LIB}/session.cpp)
target_include_directories(settingstest PRIVATE ${LIB})
target_compile_definitions(settingstest PRIVATE
    TRANSLATION_DOMAIN="kcm_schiefer"
    SCHIEFER_ROOT="${CMAKE_CURRENT_BINARY_DIR}/root"
    SCHIEFER_SOURCE="${CMAKE_CURRENT_SOURCE_DIR}/../..")
target_link_libraries(settingstest Qt6::Core Qt6::Gui Qt6::DBus Qt6::Test KF6::ConfigCore KF6::I18n)
add_test(NAME settingstest COMMAND settingstest)
