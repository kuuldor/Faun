import QtQuick
import QtQuick.Layouts
import "../components"

Flickable {
    id: root
    objectName: "homePage"

    property var appState
    property var helpers
    property var hubData: []
    property var heroItem: null
    signal navigateTo(string view, var key)

    contentWidth: width
    contentHeight: homeColumn.implicitHeight + 48
    clip: true

    ColumnLayout {
        id: homeColumn
        width: root.width
        spacing: 30
        anchors.top: parent.top
        anchors.topMargin: 26

        Rectangle {
            Layout.preferredHeight: root.helpers ? root.helpers.dp(260) : 260
            Layout.fillWidth: true
            Layout.leftMargin: 24
            Layout.rightMargin: 24
            radius: root.helpers ? root.helpers.dp(26) : 26
            color: "#192536"
            clip: true

            Image {
                anchors.fill: parent
                source: root.heroItem && root.heroItem.art && root.helpers ? root.helpers.plexImageUrl(root.heroItem.art, 0, 0) : ""
                fillMode: Image.PreserveAspectCrop
                visible: source != ""
                opacity: 0.7
            }

            Rectangle {
                anchors.fill: parent
                radius: root.helpers ? root.helpers.dp(26) : 26
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#1c2c3d" }
                    GradientStop { position: 0.6; color: "#111a26" }
                    GradientStop { position: 1.0; color: "#0c1118" }
                }
                opacity: 0.55
            }

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: root.helpers ? root.helpers.dp(100) : 100
                radius: root.helpers ? root.helpers.dp(26) : 26
                color: "#0b0f14"
                opacity: 0.6
            }

            Column {
                anchors.left: parent.left
                anchors.leftMargin: 24
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 24
                spacing: 8

                Text {
                    text: root.heroItem ? root.heroItem.title : "Welcome to Faun"
                    color: "#f2f5f9"
                    font.pixelSize: root.helpers ? root.helpers.sp(28) : 28
                    font.weight: Font.DemiBold
                }

                Text {
                    text: {
                        if (!root.heroItem || !root.helpers) return "Sign in to get started"
                        var parts = []
                        var ep = root.helpers.formatEpisodeInfo(root.heroItem)
                        if (ep) parts.push(ep)
                        if (root.heroItem.year) parts.push(root.heroItem.year)
                        var dur = root.helpers.formatDuration(root.heroItem.duration_ms)
                        if (dur) parts.push(dur)
                        if (parts.length > 0) return parts.join(" • ")
                        return root.heroItem.media_type || ""
                    }
                    color: "#b4bfcc"
                    font.pixelSize: root.helpers ? root.helpers.sp(14) : 14
                }

                Row {
                    spacing: 12
                    Rectangle {
                        width: root.helpers ? root.helpers.dp(120) : 120
                        height: root.helpers ? root.helpers.dp(38) : 38
                        radius: root.helpers ? root.helpers.dp(10) : 10
                        color: "#f1b66a"
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (root.heroItem) console.log("Play", root.heroItem.rating_key)
                        }
                        Text { anchors.centerIn: parent; color: "#1d1406"; font.pixelSize: root.helpers ? root.helpers.sp(14) : 14; font.weight: Font.DemiBold; text: "Play" }
                    }
                    Rectangle {
                        width: root.helpers ? root.helpers.dp(120) : 120
                        height: root.helpers ? root.helpers.dp(38) : 38
                        radius: root.helpers ? root.helpers.dp(10) : 10
                        color: "#1c2633"
                        border.color: "#2c3949"
                        border.width: 1
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (root.heroItem) root.navigateTo("itemdetail", root.heroItem.rating_key)
                        }
                        Text { anchors.centerIn: parent; color: "#dfe6ef"; font.pixelSize: root.helpers ? root.helpers.sp(14) : 14; text: "Details" }
                    }
                }
            }
        }

        Repeater {
            model: root.hubData
            delegate: ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 24
                Layout.rightMargin: 24
                spacing: 14

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12
                    Text { text: modelData.title; color: "#eef2f7"; font.pixelSize: root.helpers ? root.helpers.sp(20) : 20; font.weight: Font.DemiBold }
                    Text { text: modelData.items.length + " items"; color: "#6b7f96"; font.pixelSize: root.helpers ? root.helpers.sp(13) : 13 }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        Layout.preferredHeight: root.helpers ? root.helpers.dp(28) : 28
                        Layout.preferredWidth: root.helpers ? root.helpers.dp(90) : 90
                        radius: root.helpers ? root.helpers.dp(12) : 12
                        color: "#121a24"
                        border.color: "#273244"
                        border.width: 1
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.navigateTo("hubdetail", index)
                        }
                        Text { anchors.centerIn: parent; text: "See all"; color: "#9fb0c4"; font.pixelSize: root.helpers ? root.helpers.sp(12) : 12 }
                    }
                }

                Flickable {
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.helpers ? root.helpers.dp(245) : 245
                    contentWidth: listRow.implicitWidth
                    contentHeight: root.helpers ? root.helpers.dp(245) : 245
                    clip: true
                    interactive: true
                    Row {
                        id: listRow
                        spacing: 16
                        Repeater {
                            model: modelData.items
                            delegate: PosterCard {
                                itemData: modelData
                                helpers: root.helpers
                                onActivated: function(key) { root.navigateTo("itemdetail", key) }
                            }
                        }
                    }
                }
            }
        }

        Item { Layout.preferredHeight: 24 }
    }
}
