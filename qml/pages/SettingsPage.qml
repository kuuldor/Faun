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

    function connectServerUrl() {
        var url = manualServerField.text.trim()
        if (url.length === 0)
            return
        appState.connectServerUrl(url)
        root.goBack()
    }

    function optionIndex(options, value, fallback) {
        for (var i = 0; i < options.length; i++) {
            if (options[i].value === value)
                return i
        }
        return fallback
    }

    readonly property var logLevelOptions: [
        { label: "Error", value: "error" },
        { label: "Info", value: "info" },
        { label: "Debug", value: "debug" }
    ]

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
                Layout.fillWidth: true
                spacing: 12
                Text { text: "Diagnostics"; color: "#eef2f7"; font.pixelSize: root.helpers ? root.helpers.sp(22) : 22; font.weight: Font.DemiBold }
                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: "#1c2633" }
                RowLayout {
                    Layout.maximumWidth: root.helpers ? root.helpers.dp(620) : 620
                    spacing: 12
                    Text {
                        text: "Log Level"
                        color: "#9fb0c4"
                        font.pixelSize: root.helpers ? root.helpers.sp(15) : 15
                        Layout.preferredWidth: root.helpers ? root.helpers.dp(80) : 80
                    }
                    ComboBox {
                        id: logLevelCombo
                        Layout.preferredWidth: root.helpers ? root.helpers.dp(180) : 180
                        model: root.logLevelOptions
                        textRole: "label"
                        valueRole: "value"
                        currentIndex: root.optionIndex(root.logLevelOptions, appState.logLevel, 0)
                        onActivated: appState.logLevel = currentValue
                        font.pixelSize: root.helpers ? root.helpers.sp(14) : 14
                    }
                    Text {
                        text: appState.logLevel === "debug" ? "Detailed playback traces enabled"
                            : appState.logLevel === "info" ? "High-level playback logs enabled"
                            : "Only playback warnings and errors enabled"
                        color: "#8da0b5"
                        font.pixelSize: root.helpers ? root.helpers.sp(13) : 13
                        Layout.fillWidth: true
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
                Text {
                    text: "Server URL"
                    color: "#9fb0c4"
                    font.pixelSize: root.helpers ? root.helpers.sp(15) : 15
                }
                RowLayout {
                    Layout.maximumWidth: root.helpers ? root.helpers.dp(820) : 820
                    spacing: 12
                    TextField {
                        id: manualServerField
                        Layout.fillWidth: true
                        text: appState.serverUrl
                        placeholderText: "http://host:32400"
                        selectByMouse: true
                        background: Rectangle { radius: 8; color: "#101720"; border.color: "#273244"; border.width: 1 }
                        color: "#dbe3ed"
                        font.pixelSize: root.helpers ? root.helpers.sp(15) : 15
                        padding: 10
                        Keys.onReturnPressed: connectServerUrl()
                        Keys.onEnterPressed: connectServerUrl()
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
                            onClicked: connectServerUrl()
                        }
                        Text { anchors.centerIn: parent; text: "Connect"; color: "#1d1406"; font.pixelSize: root.helpers ? root.helpers.sp(14) : 14; font.weight: Font.DemiBold }
                    }
                }
                CheckBox {
                    text: "Verify HTTPS certificate"
                    checked: appState.verifyServerCertificate
                    onToggled: appState.verifyServerCertificate = checked
                    font.pixelSize: root.helpers ? root.helpers.sp(14) : 14
                    contentItem: Text {
                        text: parent.text
                        color: "#c8d3df"
                        font: parent.font
                        verticalAlignment: Text.AlignVCenter
                        leftPadding: parent.indicator.width + parent.spacing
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
                    Layout.maximumWidth: root.helpers ? root.helpers.dp(980) : 980
                    spacing: 0
                    visible: root.serverList.length > 0
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: root.helpers ? root.helpers.dp(34) : 34
                        color: "#101720"
                        border.color: "#243041"
                        border.width: 1
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 16
                            Text { text: "Name"; color: "#9fb0c4"; font.pixelSize: root.helpers ? root.helpers.sp(13) : 13; font.weight: Font.DemiBold; Layout.preferredWidth: root.helpers ? root.helpers.dp(180) : 180 }
                            Text { text: "URL"; color: "#9fb0c4"; font.pixelSize: root.helpers ? root.helpers.sp(13) : 13; font.weight: Font.DemiBold; Layout.fillWidth: true }
                            Text { text: "Status"; color: "#9fb0c4"; font.pixelSize: root.helpers ? root.helpers.sp(13) : 13; font.weight: Font.DemiBold; Layout.preferredWidth: root.helpers ? root.helpers.dp(86) : 86; horizontalAlignment: Text.AlignHCenter }
                        }
                    }
                    Repeater {
                        model: root.serverList
                        delegate: Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: root.helpers ? root.helpers.dp(64) : 64
                            radius: 0
                            color: appState.serverUrl === modelData.uri ? "#1a2d3d" : "#0f1621"
                            border.color: "#243041"
                            border.width: 1
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 16
                                Text {
                                    text: modelData.name
                                    color: "#e6edf6"
                                    font.pixelSize: root.helpers ? root.helpers.sp(15) : 15
                                    font.weight: Font.DemiBold
                                    Layout.preferredWidth: root.helpers ? root.helpers.dp(180) : 180
                                    elide: Text.ElideRight
                                    verticalAlignment: Text.AlignVCenter
                                }
                                Text {
                                    text: modelData.uri
                                    color: "#8da0b5"
                                    font.pixelSize: root.helpers ? root.helpers.sp(13) : 13
                                    Layout.fillWidth: true
                                    wrapMode: Text.WrapAnywhere
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                    verticalAlignment: Text.AlignVCenter
                                }
                                Rectangle {
                                    Layout.preferredWidth: root.helpers ? root.helpers.dp(86) : 86
                                    Layout.preferredHeight: root.helpers ? root.helpers.dp(30) : 30
                                    radius: 8
                                    color: appState.serverUrl === modelData.uri ? "#3d5a80" : "#f1b66a"
                                    MouseArea {
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            appState.connectDiscoveredServer(modelData.uri, modelData.name)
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
