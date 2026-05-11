import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: root
    objectName: "settingsPage"
    color: "transparent"

    property var appState
    property var serverList: []
    property var helpers
    signal goBack()

    function scrollByPage(direction) {
        pageFlick.scrollByPage(direction)
    }

    Flickable {
        id: pageFlick
        anchors.fill: parent
        contentWidth: width
        contentHeight: settingsColumn.implicitHeight + 40
        clip: true
        focus: true
        activeFocusOnTab: true
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        function scrollByPage(direction) {
            var maxY = Math.max(0, contentHeight - height)
            contentY = Math.max(0, Math.min(maxY, contentY + direction * height * 0.85))
        }

        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_PageDown) {
                scrollByPage(1)
                event.accepted = true
            } else if (event.key === Qt.Key_PageUp) {
                scrollByPage(-1)
                event.accepted = true
            }
        }

        ColumnLayout {
            id: settingsColumn
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 24
            anchors.top: parent.top
            anchors.topMargin: 20
            spacing: 20

            Text { text: "Settings"; color: "#eef2f7"; font.pixelSize: root.helpers ? root.helpers.sp(28) : 28; font.weight: Font.DemiBold }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 12
                Text { text: "Appearance"; color: "#eef2f7"; font.pixelSize: root.helpers ? root.helpers.sp(22) : 22; font.weight: Font.DemiBold }
                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: "#1c2633" }
                RowLayout {
                    Layout.maximumWidth: root.helpers ? root.helpers.dp(620) : 620
                    spacing: 12
                    Text {
                        text: "UI Scale"
                        color: "#9fb0c4"
                        font.pixelSize: root.helpers ? root.helpers.sp(15) : 15
                        Layout.preferredWidth: root.helpers ? root.helpers.dp(80) : 80
                    }
                    Slider {
                        id: uiScaleSlider
                        Layout.fillWidth: true
                        from: 0.8
                        to: 1.5
                        stepSize: 0.05
                        value: appState.uiScale
                        live: true
                        onMoved: appState.uiScale = value
                    }
                    Text {
                        text: Math.round(appState.uiScale * 100) + "%"
                        color: "#dbe3ed"
                        font.pixelSize: root.helpers ? root.helpers.sp(15) : 15
                        Layout.preferredWidth: root.helpers ? root.helpers.dp(52) : 52
                        horizontalAlignment: Text.AlignRight
                    }
                }
            }

            ColumnLayout {
                spacing: 12
                Text { text: "Account"; color: "#eef2f7"; font.pixelSize: root.helpers ? root.helpers.sp(22) : 22; font.weight: Font.DemiBold }
                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: "#1c2633" }
                Text {
                    text: "Status: " + appState.loginStatus
                    color: appState.authToken.length > 0 ? "#7eb87e" : "#9fb0c4"
                    font.pixelSize: root.helpers ? root.helpers.sp(16) : 16
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 40
                    radius: 10
                    color: "#0f1621"
                    border.color: "#243041"
                    border.width: 1
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 10
                        Text { text: "Token:"; color: "#9fb0c4"; font.pixelSize: root.helpers ? root.helpers.sp(15) : 15 }
                        Text {
                            text: appState.authToken.length > 0 ? appState.authToken.substring(0, 20) + "..." : "-"
                            color: "#e6edf6"
                            font.pixelSize: root.helpers ? root.helpers.sp(15) : 15
                            Layout.fillWidth: true
                            elide: Text.ElideMiddle
                        }
                    }
                }
                Rectangle {
                    width: 100
                    height: 32
                    radius: 8
                    color: "#1c2633"
                    border.color: "#2c3949"
                    border.width: 1
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: appState.startDeviceLogin()
                    }
                    Text { anchors.centerIn: parent; text: "Re-auth"; color: "#dfe6ef"; font.pixelSize: root.helpers ? root.helpers.sp(14) : 14 }
                }
            }

            ColumnLayout {
                spacing: 12
                Text { text: "Servers"; color: "#eef2f7"; font.pixelSize: root.helpers ? root.helpers.sp(22) : 22; font.weight: Font.DemiBold }
                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: "#1c2633" }
                RowLayout {
                    spacing: 12
                    TextField {
                        id: manualServerField
                        Layout.fillWidth: true
                        text: appState.serverUrl
                        placeholderText: "http://host:32400"
                        onEditingFinished: appState.serverUrl = text
                        background: Rectangle { radius: 8; color: "#101720"; border.color: "#273244"; border.width: 1 }
                        color: "#dbe3ed"
                        font.pixelSize: root.helpers ? root.helpers.sp(15) : 15
                        padding: 10
                    }
                    Rectangle {
                        width: 90
                        height: 36
                        radius: 8
                        color: "#f1b66a"
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (manualServerField.text.length > 0) {
                                    appState.serverUrl = manualServerField.text
                                    appState.refreshHubs()
                                    root.goBack()
                                }
                            }
                        }
                        Text { anchors.centerIn: parent; text: "Connect"; color: "#1d1406"; font.pixelSize: root.helpers ? root.helpers.sp(14) : 14; font.weight: Font.DemiBold }
                    }
                }
                Rectangle {
                    width: 110
                    height: 32
                    radius: 8
                    color: "#1c2633"
                    border.color: "#2c3949"
                    border.width: 1
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: appState.fetchServers()
                    }
                    Text { anchors.centerIn: parent; text: "Refresh list"; color: "#dfe6ef"; font.pixelSize: root.helpers ? root.helpers.sp(14) : 14 }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    visible: root.serverList.length > 0
                    Repeater {
                        model: root.serverList
                        delegate: Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 48
                            radius: 10
                            color: appState.serverUrl === modelData.uri ? "#1a2d3d" : "#0f1621"
                            border.color: appState.serverUrl === modelData.uri ? "#3d5a80" : "#243041"
                            border.width: 1
                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 12
                                ColumnLayout {
                                    spacing: 2
                                    Text { text: modelData.name; color: "#e6edf6"; font.pixelSize: root.helpers ? root.helpers.sp(15) : 15; font.weight: Font.DemiBold }
                                    Text { text: modelData.uri; color: "#6b7f96"; font.pixelSize: root.helpers ? root.helpers.sp(13) : 13; elide: Text.ElideMiddle; Layout.fillWidth: true }
                                }
                                Item { Layout.fillWidth: true }
                                Rectangle {
                                    width: 70
                                    height: 28
                                    radius: 8
                                    color: appState.serverUrl === modelData.uri ? "#3d5a80" : "#f1b66a"
                                    MouseArea {
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            appState.serverUrl = modelData.uri
                                            appState.serverName = modelData.name
                                            appState.refreshHubs()
                                            root.goBack()
                                        }
                                    }
                                    Text {
                                        anchors.centerIn: parent
                                        text: appState.serverUrl === modelData.uri ? "Selected" : "Connect"
                                        color: appState.serverUrl === modelData.uri ? "#c0d0e6" : "#1d1406"
                                        font.pixelSize: root.helpers ? root.helpers.sp(13) : 13
                                        font.weight: Font.DemiBold
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
