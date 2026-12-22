plasma_add_applet(org.kde.schiefer.endcap
    QML_SOURCES main.qml ${DOCK_COMMON}/DropShield.qml ${DOCK_COMMON}/Bevel.qml ${DOCK_COMMON}/KeyItem.qml ${DOCK_COMMON}/KeyGroup.qml ${DOCK_COMMON}/PanelGeometry.qml ${DOCK_COMMON}/DockRow.qml ${DOCK_COMMON}/FrameTint.qml ${DOCK_COMMON}/WheelNotch.qml config.qml ConfigGeneral.qml
    CPP_SOURCES ${DOCK_COMMON}/schieferscheme.cpp schieferendcap.cpp
    RESOURCES main.xml
    GENERATE_APPLET_CLASS
)
target_link_libraries(org.kde.schiefer.endcap PRIVATE Qt6::Quick Qt6::Widgets Qt6::DBus KF6::KirigamiPlatform Plasma::Plasma KF6::ConfigCore)
