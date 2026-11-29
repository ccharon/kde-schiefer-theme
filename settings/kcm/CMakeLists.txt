# System Settings > Colors & Themes > Schiefer; the QML pages are in ui/
kcmutils_add_qml_kcm(kcm_schiefer SOURCES kcm_schiefer.cpp)
target_link_libraries(kcm_schiefer PRIVATE schiefersettings Qt6::Quick KF6::KCMUtilsQuick KF6::AuthCore KF6::CoreAddons)
