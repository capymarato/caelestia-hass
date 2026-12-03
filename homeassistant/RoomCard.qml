pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.services

// One room: header, scenes (if any), then a two-column grid of up to 12 entities.
StyledRect {
    id: root

    required property var room

    readonly property int activeCount: room.entities.filter(e => {
        const s = Hass.states[e.entity];
        if (!s)
            return false;
        return e.kind === "thermostat" ? (s.state !== "off" && s.state !== "unavailable") : s.state === "on";
    }).length

    readonly property real contentWidth: Hass.tileWidth * 2 + Tokens.spacing.small

    implicitWidth: contentWidth + Tokens.padding.medium * 2
    implicitHeight: layout.implicitHeight + Tokens.padding.medium * 2

    radius: Tokens.rounding.extraLarge
    color: Colours.tPalette.m3surfaceContainer

    ColumnLayout {
        id: layout

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Tokens.padding.medium
        spacing: Tokens.spacing.medium

        // Header
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: Tokens.padding.extraSmall
            spacing: Tokens.spacing.small

            MaterialIcon {
                text: root.room.icon
                fill: 1
                color: Colours.palette.m3primary
                fontStyle: Tokens.font.icon.large
            }

            StyledText {
                Layout.fillWidth: true
                text: root.room.name
                elide: Text.ElideRight
                font: Tokens.font.title.medium
                color: Colours.palette.m3onSurface
            }

            StyledText {
                Layout.rightMargin: Tokens.padding.extraSmall
                visible: root.room.entities.length > 0
                text: root.activeCount > 0 ? Tr.tr("%1 on").arg(root.activeCount) : Tr.tr("All off")
                font: Tokens.font.label.medium
                color: Colours.palette.m3onSurfaceVariant
            }
        }

        // Scenes
        Flow {
            Layout.fillWidth: true
            visible: root.room.scenes.length > 0
            spacing: Tokens.spacing.small

            Repeater {
                model: root.room.scenes

                SceneChip {
                    required property var modelData

                    spec: modelData
                }
            }
        }

        // Entities (2 columns, up to 12)
        GridLayout {
            Layout.fillWidth: true
            columns: 2
            rowSpacing: Tokens.spacing.small
            columnSpacing: Tokens.spacing.small

            Repeater {
                model: root.room.entities

                EntityTile {
                    required property var modelData

                    spec: modelData
                }
            }
        }

        // Empty state
        StyledText {
            Layout.fillWidth: true
            visible: root.room.entities.length === 0 && root.room.scenes.length === 0
            horizontalAlignment: Text.AlignHCenter
            text: Tr.tr("No entities configured")
            font: Tokens.font.body.small
            color: Colours.palette.m3onSurfaceVariant
        }
    }
}
