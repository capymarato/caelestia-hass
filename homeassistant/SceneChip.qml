import QtQuick
import Caelestia.Config
import qs.components
import qs.services

// A pill-shaped button that activates a Home Assistant scene (or script).
StyledRect {
    id: root

    required property var spec

    readonly property bool available: {
        const s = Hass.states[spec.entity];
        return s !== undefined && s.state !== "unavailable";
    }
    property bool justActivated

    implicitWidth: row.implicitWidth + Tokens.padding.medium * 2
    implicitHeight: row.implicitHeight + Tokens.padding.small * 2

    radius: Tokens.rounding.full
    color: justActivated ? Colours.palette.m3primary : Colours.palette.m3secondaryContainer
    opacity: available ? 1 : 0.5

    StateLayer {
        disabled: !root.available
        color: root.justActivated ? Colours.palette.m3onPrimary : Colours.palette.m3onSecondaryContainer
        onClicked: {
            Hass.activate(root.spec.entity);
            root.justActivated = true;
            resetTimer.restart();
        }
    }

    Row {
        id: row

        anchors.centerIn: parent
        spacing: Tokens.spacing.small

        MaterialIcon {
            anchors.verticalCenter: parent.verticalCenter
            animate: true
            text: root.justActivated ? "check" : (root.spec.icon || "auto_awesome")
            fill: 1
            color: root.justActivated ? Colours.palette.m3onPrimary : Colours.palette.m3onSecondaryContainer
            fontStyle: Tokens.font.icon.small
        }

        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: Hass.friendlyName(root.spec)
            font: Tokens.font.label.large
            color: root.justActivated ? Colours.palette.m3onPrimary : Colours.palette.m3onSecondaryContainer
        }
    }

    Timer {
        id: resetTimer

        interval: 1500
        onTriggered: root.justActivated = false
    }
}
