plasma_add_applet(org.kde.schiefer.drawer
    QML_SOURCES main.qml ${DOCK_COMMON}/DropShield.qml ${DOCK_COMMON}/Bevel.qml ${DOCK_COMMON}/KeyItem.qml ${DOCK_COMMON}/KeyGroup.qml ${DOCK_COMMON}/PanelGeometry.qml ${DOCK_COMMON}/DockRow.qml ${DOCK_COMMON}/Ledge.qml ${DOCK_COMMON}/FrameTint.qml ${DOCK_COMMON}/MotifArrow.qml ${DOCK_COMMON}/Subpanel.qml ${DOCK_COMMON}/EntryFrame.qml ${DOCK_COMMON}/EntryLabel.qml ${DOCK_COMMON}/EntryRow.qml ${DOCK_COMMON}/Lamp.qml DrawerPopup.qml RunningMark.qml ClockFace.qml ${CMAKE_CURRENT_SOURCE_DIR}/../../greeter/kit/SevenSegment.js AnalogClockFace.qml DateFace.qml SystemFace.qml ${DOCK_COMMON}/TrayItemIcon.qml config.qml ConfigGeneral.qml MeterFace.qml MeterConfigPage.qml ConfigMeterAppearance.qml ConfigMeterFace.qml ConfigMeterSensors.qml
    CPP_SOURCES ${DOCK_COMMON}/schieferhelper.cpp ${DOCK_COMMON}/schieferscheme.cpp ${DOCK_COMMON}/schiefertray.cpp ${DOCK_COMMON}/cdepixmap.cpp schieferfolder.cpp schieferdrawer.cpp schiefertrash.cpp
    RESOURCES main.xml
)
target_link_libraries(org.kde.schiefer.drawer PRIVATE Qt6::Quick KF6::KirigamiPlatform Qt6::DBus KF6::KIOWidgets KF6::KIOFileWidgets KF6::KIOGui KF6::Service KF6::ConfigCore KF6::Notifications Plasma::Plasma Plasma::PlasmaQuick KSysGuard::SensorFaces KF6::GuiAddons)
# C++ strings (i18n) in the same translation domain as the applet's QML strings
target_link_libraries(org.kde.schiefer.drawer PRIVATE KF6::I18n)
target_compile_definitions(org.kde.schiefer.drawer PRIVATE TRANSLATION_DOMAIN="plasma_applet_org.kde.schiefer.drawer")
# CDE icon of the drop field
qt_add_resources(org.kde.schiefer.drawer cde FILES ${DOCK_COMMON}/cde/Fpdropz.m.pm PREFIX /schiefer/cde BASE ${DOCK_COMMON}/cde)
