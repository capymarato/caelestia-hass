pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.services

// A single controllable entity. Behaviour depends on spec.kind:
//  light       click → toggle, drag → brightness (if dimmable)
//  thermostat  click → off / last mode, drag → target temperature
//  alarm       click → toggle the input_boolean, drag → time on the input_datetime
//  switch      click → on/off only
// The tile background doubles as a fill-level indicator for the current value.
StyledClippingRect {
    id: root

    required property var spec

    readonly property string entityId: spec.entity
    readonly property string kind: spec.kind ?? Hass.kindOf(spec)
    readonly property var st: Hass.states[entityId] ?? null
    readonly property var attrs: st?.attributes ?? ({})

    readonly property bool isLight: kind === "light"
    readonly property bool isThermostat: kind === "thermostat"
    readonly property bool isAlarm: kind === "alarm"
    readonly property bool isSwitch: kind === "switch"

    readonly property bool available: st !== null && st.state !== "unavailable" && st.state !== "unknown"
    readonly property bool isOn: available && (isThermostat ? st.state !== "off" : st.state === "on")

    // Alarm time in minutes after midnight (null if the input_datetime is missing)
    readonly property var alarmTime: isAlarm && spec.time ? Hass.timeOf(spec.time) : null

    readonly property bool adjustable: {
        if (!available)
            return false;
        if (isLight)
            return Hass.isLightDimmable(attrs);
        if (isThermostat)
            return typeof attrs.temperature === "number";
        if (isAlarm)
            return alarmTime !== null && Hass.isAvailable(spec.time);
        return false;
    }

    // Value range in "user" units: % for lights, degrees for thermostats, minutes for alarms
    readonly property real minValue: isLight ? 0 : isThermostat ? (attrs.min_temp ?? 7) : isAlarm ? Hass.alarmMin : 0
    readonly property real maxValue: isLight ? 100 : isThermostat ? (attrs.max_temp ?? 35) : isAlarm ? Hass.alarmMax : 1
    readonly property real step: {
        if (isLight)
            return 1;
        if (isThermostat)
            return attrs.target_temp_step ?? (Hass.tempUnit === "°F" ? 1 : 0.5);
        if (isAlarm)
            return Hass.alarmStep;
        return 1;
    }
    // How much the value changes when dragging across the full tile width.
    readonly property real dragRange: {
        if (isThermostat)
            return Math.min(maxValue - minValue, Hass.thermostatDragRange);
        if (isAlarm)
            return Math.min(maxValue - minValue, Hass.alarmDragRange);
        return maxValue - minValue;
    }

    readonly property real stateValue: {
        if (isLight)
            return isOn ? Math.round((attrs.brightness ?? 255) / 2.55) : 0;
        if (isThermostat)
            return attrs.temperature ?? minValue;
        if (isAlarm)
            return alarmTime ?? minValue;
        return isOn ? 1 : 0;
    }

    // Value change per scroll notch
    readonly property real scrollStep: isLight ? Hass.lightScrollStep : step

    property real dragValue
    property bool dragging // true while dragging *or* scrolling: shows the value readout
    readonly property real shownValue: dragging ? dragValue : stateValue

    readonly property real level: {
        if (!adjustable)
            return isOn ? 1 : 0;
        return CUtils.clamp((shownValue - minValue) / Math.max(maxValue - minValue, 0.0001), 0, 1);
    }

    // Accent colours come from the dynamic M3 palette, see Hass.accentFor()
    readonly property string accentRole: Hass.accentFor(kind)
    readonly property color accent: Colours.palette[`m3${accentRole}`]
    readonly property color accentFg: Colours.palette[`m3on${accentRole.charAt(0).toUpperCase()}${accentRole.slice(1)}`]
    readonly property bool active: isOn || dragging

    function snap(v: real): real {
        // Snap relative to minValue so alarm steps line up with the lower limit
        return CUtils.clamp(minValue + Math.round((v - minValue) / step) * step, minValue, maxValue);
    }

    // Sends the value chosen by dragging or scrolling to Home Assistant
    function commitValue(): void {
        const changed = dragValue !== stateValue;
        if (isLight && changed)
            Hass.setBrightness(entityId, dragValue);
        else if (isThermostat && (changed || !isOn))
            Hass.setTemperature(entityId, dragValue, spec);
        else if (isAlarm && (changed || !isOn))
            Hass.setAlarmTime(spec, dragValue);
    }

    function formatValue(v: real): string {
        if (isLight)
            return v <= 0 ? Tr.tr("Off") : `${Math.round(v)}%`;
        if (isThermostat)
            return `${v.toFixed(step < 1 ? 1 : 0)}°`;
        if (isAlarm)
            return Hass.formatMinutes(v);
        return "";
    }

    function formatTemp(v: var): string {
        return typeof v === "number" ? `${v.toFixed(1)}°` : "--";
    }

    readonly property string subtitle: {
        if (!st)
            return Tr.tr("Not found");
        if (!available)
            return Tr.tr("Unavailable");
        if (isLight)
            return isOn ? (Hass.isLightDimmable(attrs) ? Tr.tr("On · %1").arg(formatValue(stateValue)) : Tr.tr("On")) : Tr.tr("Off");
        if (isThermostat) {
            const current = formatTemp(attrs.current_temperature);
            if (!isOn)
                return Tr.tr("Off · %1").arg(current);
            return Tr.tr("%1 → %2").arg(current).arg(typeof attrs.temperature === "number" ? formatValue(attrs.temperature) : "--");
        }
        if (isAlarm) {
            if (alarmTime === null)
                return isOn ? Tr.tr("On · no time") : Tr.tr("Off");
            return isOn ? Tr.tr("Rings at %1").arg(formatValue(alarmTime)) : Tr.tr("Off · %1").arg(formatValue(alarmTime));
        }
        return isOn ? Tr.tr("On") : Tr.tr("Off");
    }

    readonly property string iconName: {
        if (spec.icon)
            return spec.icon;
        if (isLight)
            return "lightbulb";
        if (isThermostat)
            return attrs.hvac_action === "cooling" ? "mode_cool" : attrs.hvac_action === "heating" ? "heat" : "thermostat";
        if (isAlarm)
            return isOn ? "alarm_on" : "alarm_off";
        return "power";
    }

    implicitWidth: Hass.tileWidth
    implicitHeight: Math.max(Hass.tileHeight, content.implicitHeight + Tokens.padding.medium * 2)
    Layout.fillWidth: true

    radius: Tokens.rounding.large
    color: Colours.tPalette.m3surfaceContainerHigh
    opacity: available ? 1 : 0.5

    // ───────────── Fill-level indicator ─────────────
    StyledRect {
        id: fill

        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom

        implicitWidth: root.width * root.level
        color: Qt.alpha(root.accent, root.dragging ? 0.38 : root.active ? 0.26 : 0.1)

        Behavior on implicitWidth {
            enabled: !root.dragging

            Anim {}
        }
    }

    // ───────────── Interaction ─────────────
    StateLayer {
        id: mouse

        property bool captured
        property real startValue
        property real wheelAccum

        disabled: !root.available
        preventStealing: root.adjustable // keep the dashboard's tab swipe from stealing the drag
        cursorShape: root.available ? Qt.PointingHandCursor : Qt.ArrowCursor
        color: root.active ? root.accent : Colours.palette.m3onSurface

        onPositionChanged: e => {
            if (!pressed || !root.adjustable)
                return;
            if (!captured) {
                if (Math.abs(e.x - pressX) < Tokens.spacing.small)
                    return; // below drag threshold, still a click
                captured = true;
                scrollCommit.stop();
                startValue = scrollCommit.pending ? root.dragValue : root.stateValue;
                scrollCommit.pending = false;
                root.dragValue = startValue;
                root.dragging = true;
            }
            const delta = (e.x - pressX) / width * root.dragRange;
            root.dragValue = root.snap(startValue + delta);
        }

        onReleased: {
            if (captured) {
                root.commitValue();
            } else if (scrollCommit.pending) {
                scrollCommit.triggered(); // click during a pending scroll: commit it first
            } else if (containsMouse) {
                Hass.toggle(root.spec);
            }
            captured = false;
            root.dragging = false;
        }

        onCanceled: {
            captured = false;
            if (!scrollCommit.pending)
                root.dragging = false;
        }

        // Scrolling works like dragging: one notch = one scrollStep (up/right = more).
        // The value is sent once scrolling has paused for scrollCommitDelay ms.
        onWheel: e => {
            if (!root.adjustable || captured) {
                e.accepted = false; // let the dashboard handle it
                return;
            }
            const delta = e.angleDelta.y !== 0 ? e.angleDelta.y : -e.angleDelta.x;
            wheelAccum += delta; // same direction convention as caelestia's bar (volume/brightness)
            const notches = Math.trunc(wheelAccum / 120);
            if (notches === 0)
                return; // touchpads send small deltas, wait for a full notch
            wheelAccum -= notches * 120;

            if (!scrollCommit.pending) {
                root.dragValue = root.stateValue;
                scrollCommit.pending = true;
            }
            root.dragging = true;
            root.dragValue = root.snap(root.dragValue + notches * root.scrollStep);
            scrollCommit.restart();
        }
    }

    Timer {
        id: scrollCommit

        property bool pending

        interval: Hass.scrollCommitDelay
        onTriggered: {
            if (!pending)
                return;
            pending = false;
            mouse.wheelAccum = 0;
            root.commitValue();
            root.dragging = false;
        }
    }

    // ───────────── Content ─────────────
    ColumnLayout {
        id: content

        anchors.fill: parent
        anchors.margins: Tokens.padding.medium
        spacing: Tokens.spacing.small
        opacity: root.dragging ? 0 : 1

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small

            StyledRect {
                implicitWidth: icon.implicitHeight + Tokens.padding.small
                implicitHeight: implicitWidth
                radius: Tokens.rounding.full
                color: root.isOn ? root.accent : Colours.tPalette.m3surfaceContainerHighest

                MaterialIcon {
                    id: icon

                    anchors.centerIn: parent
                    text: root.iconName
                    fill: root.isOn ? 1 : 0
                    color: root.isOn ? root.accentFg : Colours.palette.m3onSurfaceVariant
                    fontStyle: Tokens.font.icon.medium

                    Behavior on fill {
                        Anim {
                            type: Anim.DefaultEffects
                        }
                    }
                }
            }

            Item {
                Layout.fillWidth: true
            }

            StyledText {
                visible: root.adjustable && root.isOn
                text: root.formatValue(root.stateValue)
                font: Tokens.font.label.large
                color: root.accent
            }
        }

        Item {
            Layout.fillHeight: true
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            StyledText {
                Layout.fillWidth: true
                text: Hass.friendlyName(root.spec)
                elide: Text.ElideRight
                font: Tokens.font.body.builders.medium.weight(Font.DemiBold).build()
                color: Colours.palette.m3onSurface
            }

            StyledText {
                Layout.fillWidth: true
                text: root.subtitle
                elide: Text.ElideRight
                font: Tokens.font.body.small
                color: Colours.palette.m3onSurfaceVariant
            }
        }

        Behavior on opacity {
            Anim {
                type: Anim.FastEffects
            }
        }
    }

    // Value readout while dragging
    ColumnLayout {
        anchors.centerIn: parent
        spacing: -Tokens.spacing.extraSmall
        opacity: root.dragging ? 1 : 0
        scale: root.dragging ? 1 : 0.85

        StyledText {
            Layout.alignment: Qt.AlignHCenter
            text: root.formatValue(root.dragValue)
            font: Tokens.font.headline.medium
            color: root.accent
        }

        StyledText {
            Layout.alignment: Qt.AlignHCenter
            text: root.isLight ? Tr.tr("Brightness") : root.isAlarm ? Tr.tr("Alarm") : Tr.tr("Target")
            font: Tokens.font.label.small
            color: Colours.palette.m3onSurfaceVariant
        }

        Behavior on opacity {
            Anim {
                type: Anim.FastEffects
            }
        }

        Behavior on scale {
            Anim {
                type: Anim.FastSpatial
            }
        }
    }
}
