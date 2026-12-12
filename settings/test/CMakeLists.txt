# Standalone test of the System Settings module (not part of the package):
#   cmake -S settings/test -B settings/test/build -G Ninja && cmake --build settings/test/build
#   settings/test/build/kcmclicktest          (tests settings/build/bin/plasma/kcms/systemsettings/kcm_schiefer.so)
cmake_minimum_required(VERSION 3.16)
project(schiefer-kcmclicktest)
set(CMAKE_CXX_STANDARD 20)
find_package(Qt6 REQUIRED COMPONENTS Core Gui Qml Quick Test)
find_package(KF6CoreAddons REQUIRED)
find_package(KF6KCMUtils REQUIRED)
add_executable(kcmclicktest kcmclicktest.cpp)
target_compile_definitions(kcmclicktest PRIVATE
    SCHIEFER_KCM_DEFAULT="${CMAKE_CURRENT_SOURCE_DIR}/../build/bin/plasma/kcms/systemsettings/kcm_schiefer.so")
target_link_libraries(kcmclicktest Qt6::Gui Qt6::Test Qt6::Qml Qt6::Quick KF6::CoreAddons KF6::KCMUtilsQuick)
