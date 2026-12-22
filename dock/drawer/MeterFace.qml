/*
 * Face of the performance meter drawer: one sunken activity bar per sensor, side by side,
 * as in the Solaris CDE Performance Meter (sdtperfmeter). Sensors and colors come from the
 * face controller, so the bars show what the chart in the open drawer shows.
 * The bars stand on the field color, which the text colors of a scheme are made for; a 1 px line keeps
 * their height readable where a color comes close to it.
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
pragma ComponentBehavior: Bound

import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import org.kde.ksysguard.sensors as Sensors
import org.kde.ksysguard.formatter as Formatter

Item {
    id: face

    required property var controller
    // the field holds at most this many bars
    readonly property int maxBars: 4
    readonly property int count: sensorsModel.revision >= 0 ? Math.min(sensorsModel.columnCount(), maxBars) : 0
    readonly property int gap: 2
    readonly property int barWidth: count > 0 ? Math.floor((width - (count - 1) * gap) / count) : 0
    // "Name: value" per bar, for the tooltip
    readonly property var lines: {
        const out = [];
        for (let c = 0; c < count; ++c)
            out.push(i18nc("sensor name: value", "%1: %2", cell(c, Sensors.SensorDataModel.Name), cell(c, Sensors.SensorDataModel.FormattedValue)));
        return out;
    }

    Sensors.SensorDataModel {
        id: sensorsModel
        sensors: face.controller ? face.controller.highPrioritySensorIds : []
        sensorColors: face.controller ? face.controller.sensorColors : ({})
        sensorLabels: face.controller ? face.controller.sensorLabels : ({})
        updateRateLimit: face.controller ? face.controller.updateRateLimit : 0
        // bindings that read cells go through cell(), which reads this: the model has no
        // per-cell notification in QML
        property int revision: 0
        onDataChanged: revision++
        onHeaderDataChanged: Qt.callLater(face.seedColors)
        onModelReset: revision++
        onColumnsInserted: revision++
        onColumnsRemoved: revision++
        onReadyChanged: Qt.callLater(face.seedColors)
    }
    function cell(column, role) {
        // bars can outlive their column while the model shrinks
        if (sensorsModel.revision < 0 || column >= sensorsModel.columnCount() || sensorsModel.rowCount() === 0)
            return undefined;
        return sensorsModel.data(sensorsModel.index(0, column), role);
    }

    // Scale of a bar: the sensor's own range; temperatures without a plausible maximum go to
    // 100 °C, other sensors without one to the highest value seen
    function upper(column, value) {
        const min = cell(column, Sensors.SensorDataModel.Minimum) ?? 0;
        const max = cell(column, Sensors.SensorDataModel.Maximum) ?? 0;
        const unit = cell(column, Sensors.SensorDataModel.Unit);
        if (unit === Formatter.Units.UnitCelsius)
            return (max > min && max <= 2000) ? max : 100;
        if (max > min)
            return max;
        peaks[column] = Math.max(peaks[column] ?? 0, value);
        return peaks[column] > 0 ? peaks[column] : 1;
    }
    property var peaks: ({})

    // first start: colors from the color scheme instead of the ones libksysguard generates;
    // written once, after that the sensor page owns them
    readonly property var schemeColors: [Kirigami.Theme.highlightColor, Kirigami.Theme.negativeTextColor,
                                         Kirigami.Theme.positiveTextColor, Kirigami.Theme.neutralTextColor]
    function seedColors() {
        if (!controller || Plasmoid.configuration.meterColorsSet || count === 0 || !sensorsModel.ready)
            return;
        const colors = {};
        for (let c = 0; c < count; ++c) {
            // a pattern such as power/.*/chargePercentage is resolved later
            const id = cell(c, Sensors.SensorDataModel.SensorId);
            if (!id || id.includes("*"))
                return;
            colors[id] = schemeColors[c % schemeColors.length].toString();
        }
        controller.sensorColors = colors;
        Plasmoid.configuration.meterColorsSet = true;
    }
    onCountChanged: {
        peaks = {};
        Qt.callLater(seedColors);
    }

    Item {
        id: field
        Kirigami.Theme.inherit: false
        Kirigami.Theme.colorSet: Kirigami.Theme.View
        readonly property color color: Kirigami.Theme.backgroundColor
    }

    Row {
        anchors.fill: parent
        spacing: face.gap
        Repeater {
            model: face.count
            delegate: Bevel {
                id: bar
                required property int index
                readonly property real value: Number(face.cell(index, Sensors.SensorDataModel.Value)) || 0
                readonly property real low: Number(face.cell(index, Sensors.SensorDataModel.Minimum)) || 0
                readonly property real high: face.upper(index, value)
                readonly property real level: Math.max(0, Math.min(1, (value - low) / Math.max(1e-9, high - low)))
                readonly property color barColor: face.cell(index, Sensors.SensorDataModel.Color) || Kirigami.Theme.highlightColor
                width: face.barWidth
                height: face.height
                sunken: true
                depth: 1
                crisp: true
                base: Kirigami.Theme.backgroundColor
                fill: field.color
                Rectangle {
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: bar.px }
                    height: Math.round((parent.height - 2 * bar.px) * bar.level)
                    color: bar.barColor
                    border.width: bar.px
                    border.color: Scheme.visibleOn(color, field.color)
                }
            }
        }
    }
}
