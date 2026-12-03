pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.containers
import qs.components.controls
import qs.services

// Side panel listing selected automations with an on/off switch each.
StyledRect {
    id: root

    readonly property int enabledCount: Hass.automations.filter(a => Hass.states[a.entity]?.state === "on").length
    readonly property real rowHeight: rowMetrics.implicitHeight

    implicitWidth: Hass.automationsWidth
    implicitHeight: layout.implicitHeight + Tokens.padding.medium * 2

    radius: Tokens.rounding.extraLarge
    color: Colours.tPalette.m3surfaceContainer

    function relativeTime(iso: var): string {
        if (!iso)
            return Tr.tr("Never triggered");
        const diff = (Date.now() - new Date(iso).getTime()) / 60000;
        if (isNaN(diff))
            return "";
        if (diff < 1)
            return Tr.tr("Triggered just now");
        if (diff < 60)
            return Tr.tr("Triggered %1 min ago").arg(Math.floor(diff));
        if (diff < 60 * 24)
            return Tr.tr("Triggered %1 h ago").arg(Math.floor(diff / 60));
        return Tr.tr("Triggered %1").arg(Qt.formatDate(new Date(iso), "d MMM"));
    }

    ColumnLayout {
        id: layout

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Tokens.padding.medium
        spacing: Tokens.spacing.medium

        // Header (same style as RoomCard)
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: Tokens.padding.extraSmall
            spacing: Tokens.spacing.small

            MaterialIcon {
                text: "automation"
                fill: 1
                color: Colours.palette.m3primary
                fontStyle: Tokens.font.icon.large
            }

            StyledText {
                Layout.fillWidth: true
                text: Tr.tr("Automations")
                elide: Text.ElideRight
                font: Tokens.font.title.medium
                color: Colours.palette.m3onSurface
            }

            StyledText {
                Layout.rightMargin: Tokens.padding.extraSmall
                text: Tr.tr("%1/%2 on").arg(root.enabledCount).arg(Hass.automations.length)
                font: Tokens.font.label.medium
                color: Colours.palette.m3onSurfaceVariant
            }
        }

        StyledListView {
            id: list

            Layout.fillWidth: true
            implicitHeight: {
                const n = Math.min(count, Math.max(1, Hass.automationsMaxVisible));
                return n * root.rowHeight + Math.max(0, n - 1) * spacing;
            }

            clip: true
            spacing: Tokens.spacing.small
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds

            model: Hass.automations

            delegate: AutomationRow {
                required property var modelData

                width: list.width
                spec: modelData
            }
        }
    }

    // Invisible row used to measure the row height for the list's implicit height
    AutomationRow {
        id: rowMetrics

        visible: false
        spec: ({
                entity: "automation.metrics"
            })
    }

    component AutomationRow: StyledRect {
        id: row

        required property var spec

        readonly property var st: Hass.states[spec.entity] ?? null
        readonly property bool available: st !== null && st.state !== "unavailable" && st.state !== "unknown"
        readonly property bool isOn: available && st.state === "on"

        implicitHeight: rowLayout.implicitHeight + Tokens.padding.small * 2
        radius: Tokens.rounding.large
        color: Colours.tPalette.m3surfaceContainerHigh
        opacity: available ? 1 : 0.5

        StateLayer {
            disabled: !row.available
            onClicked: Hass.setSwitch(row.spec.entity, !row.isOn)
        }

        RowLayout {
            id: rowLayout

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: Tokens.padding.small
            anchors.rightMargin: Tokens.padding.small
            spacing: Tokens.spacing.small

            StyledRect {
                implicitWidth: rowIcon.implicitHeight + Tokens.padding.small
                implicitHeight: implicitWidth
                radius: Tokens.rounding.full
                color: row.isOn ? Colours.palette.m3primaryContainer : Colours.tPalette.m3surfaceContainerHighest

                MaterialIcon {
                    id: rowIcon

                    anchors.centerIn: parent
                    text: row.spec.icon || "smart_toy"
                    fill: row.isOn ? 1 : 0
                    color: row.isOn ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurfaceVariant
                    fontStyle: Tokens.font.icon.small
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                StyledText {
                    Layout.fillWidth: true
                    text: Hass.friendlyName(row.spec)
                    elide: Text.ElideRight
                    font: Tokens.font.body.builders.medium.weight(Font.DemiBold).build()
                    color: Colours.palette.m3onSurface
                }

                StyledText {
                    Layout.fillWidth: true
                    text: !row.st ? Tr.tr("Not found") : !row.available ? Tr.tr("Unavailable") : root.relativeTime(row.st.attributes?.last_triggered)
                    elide: Text.ElideRight
                    font: Tokens.font.body.small
                    color: Colours.palette.m3onSurfaceVariant
                }
            }

            StyledSwitch {
                id: toggle

                disabled: !row.available
                checked: row.isOn
                onToggled: {
                    Hass.setSwitch(row.spec.entity, checked);
                    checked = Qt.binding(() => row.isOn);
                }
            }
        }
    }
}
