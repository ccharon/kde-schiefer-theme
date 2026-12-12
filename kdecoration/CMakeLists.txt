cmake_minimum_required(VERSION 3.16)
file(STRINGS ${CMAKE_CURRENT_SOURCE_DIR}/../VERSION SCHIEFER_VERSION LIMIT_COUNT 1)
project(schiefer-decoration VERSION ${SCHIEFER_VERSION})

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
# common/schiefercolors.h must round like Motif; FMA contraction and -ffast-math shift the luminosity
add_compile_options(-ffp-contract=off -fno-associative-math)

find_package(ECM 6.0 REQUIRED NO_MODULE)
set(CMAKE_MODULE_PATH ${ECM_MODULE_PATH})
set(QT_MAJOR_VERSION 6)
include(KDEInstallDirs6)
include(KDECMakeSettings)
include(KDECompilerSettings NO_POLICY_SCOPE)

find_package(Qt6 6.6 REQUIRED COMPONENTS Core Gui DBus)
find_package(KF6 6.0 REQUIRED COMPONENTS CoreAddons Config)
# DecorationButtonType::ExcludeFromCapture
find_package(KDecoration3 6.6 REQUIRED)

# shared color core (Motif formula), header only
include_directories(${CMAKE_CURRENT_SOURCE_DIR}/../common)

add_library(schieferdecoration MODULE retrodecoration.cpp)
set_target_properties(schieferdecoration PROPERTIES OUTPUT_NAME schiefer)
target_link_libraries(schieferdecoration PRIVATE
    Qt6::Core Qt6::Gui Qt6::DBus KF6::CoreAddons KF6::ConfigCore KF6::ConfigGui KDecoration3::KDecoration)

# KWin finds the build through QT_PLUGIN_PATH=build/plugins (tools/screenshot.sh, test-nested.sh)
add_custom_command(TARGET schieferdecoration POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E make_directory ${CMAKE_BINARY_DIR}/plugins/${KDECORATION_PLUGIN_DIR}
    COMMAND ${CMAKE_COMMAND} -E create_symlink $<TARGET_FILE:schieferdecoration> ${CMAKE_BINARY_DIR}/plugins/${KDECORATION_PLUGIN_DIR}/schiefer.so)

install(TARGETS schieferdecoration DESTINATION ${KDE_INSTALL_PLUGINDIR}/${KDECORATION_PLUGIN_DIR})
