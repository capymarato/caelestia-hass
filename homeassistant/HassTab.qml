pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.services
import qs.utils

// Dashboard tab: up to four rooms side by side.
Item {
    id: root

    implicitWidth: layout.implicitWidth
    implicitHeight: layout.implicitHeight

    Component.onCompleted: {
        Hass.consumers++;
        Hass.refresh();
    }
    Component.onDestruction: Hass.consumers--

    ColumnLayout {
        id: layout

        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Tokens.spacing.medium

        // Status line: only shown in demo mode or when something is wrong.
        StyledRect {
            id: status

            readonly property bool isError: !Hass.demo && Hass.lastError !== ""

            Layout.fillWidth: true
            visible: Hass.demo || isError
            implicitHeight: statusRow.implicitHeight + Tokens.padding.small * 2

            radius: Tokens.rounding.full
            color: isError ? Colours.palette.m3errorContainer : Colours.tPalette.m3surfaceContainer

            RowLayout {
                id: statusRow

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: Tokens.padding.large
                anchors.rightMargin: Tokens.padding.large
                spacing: Tokens.spacing.small

                MaterialIcon {
                    text: status.isError ? "cloud_off" : "science"
                    color: status.isError ? Colours.palette.m3onErrorContainer : Colours.palette.m3tertiary
                    fontStyle: Tokens.font.icon.small
                }

                StyledText {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: status.isError ? Tr.tr("Home Assistant: %1").arg(Hass.lastError) : Tr.tr("Demo mode: set \"url\" and \"token\" in %1 to control your home").arg(Paths.shortenHome(Hass.configPath))
                    font: Tokens.font.body.small
                    color: status.isError ? Colours.palette.m3onErrorContainer : Colours.palette.m3onSurfaceVariant
                }
            }
        }

        RowLayout {
            id: rooms

            spacing: Tokens.spacing.medium

            Repeater {
                model: Hass.rooms

                RoomCard {
                    required property var modelData

                    Layout.alignment: Qt.AlignTop
                    Layout.fillHeight: true
                    room: modelData
                }
            }

            AutomationList {
                Layout.alignment: Qt.AlignTop
                Layout.fillHeight: true
                visible: Hass.automations.length > 0
            }
        }

        // No rooms configured
        ColumnLayout {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: Tokens.sizes.dashboard.perfPlaceholderWidth
            Layout.topMargin: Tokens.padding.extraLarge
            Layout.bottomMargin: Tokens.padding.extraLarge
            visible: Hass.rooms.length === 0
            spacing: Tokens.spacing.medium

            MaterialIcon {
                Layout.alignment: Qt.AlignHCenter
                text: "home_iot_device"
                fontStyle: Tokens.font.icon.builders.extraLarge.scale(2).build()
                color: Colours.palette.m3onSurfaceVariant
            }

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                text: Tr.tr("No rooms configured")
                font: Tokens.font.title.large
                color: Colours.palette.m3onSurface
            }

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                text: Tr.tr("Add rooms to %1").arg(Paths.shortenHome(Hass.configPath))
                font: Tokens.font.body.small
                color: Colours.palette.m3onSurfaceVariant
            }
        }
    }
}
