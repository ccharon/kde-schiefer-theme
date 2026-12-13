// SPDX-License-Identifier: GPL-2.0-or-later
// Check box for one on/off option of kcm.values, with a description below.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

ColumnLayout {
    id: item

    required property string key
    property alias text: box.text
    property string description
    // An unavailable option has nothing to switch; this text says why.
    property string unavailableText: i18n("Needs a running Plasma session.")
    readonly property var value: kcm.values[key]
    readonly property bool available: kcm.unavailable.indexOf(key) < 0

    spacing: 0
    Layout.fillWidth: true
    Layout.maximumWidth: Kirigami.Units.gridUnit * 26

    QQC2.CheckBox {
        id: box
        enabled: item.available
        checkState: item.value === undefined ? Qt.PartiallyChecked : (item.value ? Qt.Checked : Qt.Unchecked)
        nextCheckState: function () {
            return checkState === Qt.Checked ? Qt.Unchecked : Qt.Checked;
        }
        // toggled() does not come when nextCheckState sets the state
        onClicked: kcm.values[item.key] = (checkState === Qt.Checked)

        KCM.SettingHighlighter {
            highlight: item.available && item.value !== undefined && kcm.defaults[item.key] !== undefined
                && item.value !== kcm.defaults[item.key]
        }
    }

    QQC2.Label {
        Layout.fillWidth: true
        leftPadding: box.indicator ? box.indicator.width + box.spacing : 0
        visible: text.length > 0
        text: !item.available ? item.unavailableText
            : item.value === undefined ? i18n("Mixed or unknown state. Choosing a value sets it everywhere.")
            : item.description
        wrapMode: Text.Wrap
        font: Kirigami.Theme.smallFont
        opacity: 0.75
    }
}
