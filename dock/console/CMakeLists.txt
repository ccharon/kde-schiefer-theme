plasma_add_applet(org.kde.schiefer.console
    QML_SOURCES main.qml ${DOCK_COMMON}/DropShield.qml ${DOCK_COMMON}/Bevel.qml ${DOCK_COMMON}/KeyItem.qml ${DOCK_COMMON}/KeyGroup.qml ${DOCK_COMMON}/PanelGeometry.qml ${DOCK_COMMON}/DockRow.qml ${DOCK_COMMON}/Ledge.qml ${DOCK_COMMON}/FrameTint.qml ${DOCK_COMMON}/MotifArrow.qml ${DOCK_COMMON}/Lamp.qml ${DOCK_COMMON}/WheelNotch.qml TaskButton.qml config.qml ConfigGeneral.qml
    CPP_SOURCES ${DOCK_COMMON}/schieferhelper.cpp ${DOCK_COMMON}/schieferscheme.cpp ${DOCK_COMMON}/cdepixmap.cpp
    RESOURCES main.xml
    GENERATE_APPLET_CLASS
)
target_link_libraries(org.kde.schiefer.console PRIVATE Qt6::Quick KF6::KirigamiPlatform Qt6::DBus KF6::KIOWidgets KF6::KIOGui KF6::Service KF6::ConfigCore KF6::Notifications KF6::GuiAddons)
# C++ strings (i18n) in the same translation domain as the applet's QML strings
target_link_libraries(org.kde.schiefer.console PRIVATE KF6::I18n)
target_compile_definitions(org.kde.schiefer.console PRIVATE TRANSLATION_DOMAIN="plasma_applet_org.kde.schiefer.console")
# CDE icons of the switch (lock, busy lamp, EXIT)
qt_add_resources(org.kde.schiefer.console cde FILES ${DOCK_COMMON}/cde/Fplock.s.pm ${DOCK_COMMON}/cde/Fplite.s.pm ${DOCK_COMMON}/cde/FpliteY.s.pm ${DOCK_COMMON}/cde/Fpexit.s.pm PREFIX /schiefer/cde BASE ${DOCK_COMMON}/cde)
