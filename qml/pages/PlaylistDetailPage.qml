import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../components"

Item {
    id: root
    objectName: "playlistDetailPage"

    property var appState
    property var helpers
    property string playlistKey: ""
    property var detail: {
        try { return JSON.parse(appState.itemDetailJson) } catch (e) { return null }
    }
    property var childItems: {
        try { return JSON.parse(appState.childrenJson) } catch (e) { return [] }
    }

    signal navigateTo(string view, var key)

    Component.onCompleted: loadPlaylist()
    onPlaylistKeyChanged: loadPlaylist()

    function scrollByPage(direction) {
        pageFlick.scrollByPage(direction)
    }

    function loadPlaylist() {
        if (playlistKey) {
            appState.showItemDetail(playlistKey)
            appState.browsePlaylistItems(playlistKey)
        }
    }

    function itemMetaText(item) {
        if (!item || !helpers)
            return ""

        var parts = []
        var artist = item.grandparent_title || item.grandparentTitle || item.parent_title || item.parentTitle || ""
        var album = item.parent_title || item.parentTitle || ""
        var dur = helpers.formatDuration(item.duration_ms)
        if (artist)
            parts.push(artist)
        if (album && album !== artist)
            parts.push(album)
        if (dur)
            parts.push(dur)
        return parts.join("  •  ")
    }

    function playItem(item) {
        var key = item ? (item.rating_key || item.ratingKey || "").toString() : ""
        if (key.length > 0 && key !== "0")
            appState.preparePlaybackFromItems(key, JSON.stringify(childItems))
    }

    Flickable {
        id: pageFlick
        anchors.fill: parent
        contentWidth: width
        contentHeight: detailColumn.implicitHeight + 40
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
            id: detailColumn
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 28
            anchors.top: parent.top
            anchors.topMargin: 24
            spacing: 20

            Text {
                text: root.detail ? root.detail.title || "" : "Loading..."
                color: "#eef2f7"
                font.pixelSize: root.helpers ? root.helpers.sp(28) : 28
                font.weight: Font.DemiBold
            }

            Text {
                visible: root.detail != null
                text: {
                    if (!root.detail) return ""
                    var parts = []
                    if (root.childItems.length > 0)
                        parts.push(root.childItems.length + " items")
                    else if (root.detail.leafCount > 0)
                        parts.push(root.detail.leafCount + " items")
                    return parts.join("  •  ")
                }
                color: "#9fb0c4"
                font.pixelSize: root.helpers ? root.helpers.sp(14) : 14
            }

            Text {
                visible: !!(root.detail && root.detail.summary && root.detail.summary.length > 0)
                text: root.detail ? (root.detail.summary || "") : ""
                color: "#8b9bb5"
                font.pixelSize: root.helpers ? root.helpers.sp(14) : 14
                wrapMode: Text.WordWrap
                Layout.maximumWidth: root.helpers ? root.helpers.dp(600) : 600
                Layout.fillWidth: true
            }

            Rectangle {
                visible: root.childItems.length > 0
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: "#1c2633"
            }

            Repeater {
                visible: root.childItems.length > 0
                model: root.childItems
                delegate: Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.helpers ? root.helpers.dp(54) : 54
                    radius: root.helpers ? root.helpers.dp(8) : 8
                    color: itemHover.hovered ? "#1a2430" : "transparent"
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: root.helpers ? root.helpers.dp(8) : 8
                        spacing: root.helpers ? root.helpers.dp(12) : 12

                        Text {
                            text: (index + 1) + ""
                            color: "#6b7f96"
                            font.pixelSize: root.helpers ? root.helpers.sp(14) : 14
                            Layout.preferredWidth: 28
                            horizontalAlignment: Text.AlignRight
                        }

                        Rectangle {
                            Layout.preferredWidth: root.helpers ? root.helpers.dp(42) : 42
                            Layout.preferredHeight: root.helpers ? root.helpers.dp(42) : 42
                            radius: root.helpers ? root.helpers.dp(5) : 5
                            color: "#111823"
                            border.color: "#263140"
                            border.width: 1
                            clip: true

                            Image {
                                id: playlistItemArt
                                anchors.fill: parent
                                source: root.helpers ? root.helpers.posterUrl(modelData) : ""
                                fillMode: Image.PreserveAspectCrop
                                visible: source != ""
                            }

                            Text {
                                anchors.centerIn: parent
                                text: "♪"
                                color: "#5f7084"
                                font.pixelSize: root.helpers ? root.helpers.sp(17) : 17
                                visible: !playlistItemArt.visible
                            }
                        }

                        ColumnLayout {
                            spacing: 2
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter

                            Text {
                                text: modelData.title || ""
                                color: "#dbe3ed"
                                font.pixelSize: root.helpers ? root.helpers.sp(14) : 14
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                                maximumLineCount: 1
                                Layout.fillWidth: true
                            }

                            Text {
                                text: root.itemMetaText(modelData)
                                color: "#7f90a6"
                                font.pixelSize: root.helpers ? root.helpers.sp(11) : 11
                                visible: text.length > 0
                                elide: Text.ElideRight
                                maximumLineCount: 1
                                Layout.fillWidth: true
                            }
                        }
                    }
                    HoverHandler { id: itemHover }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.playItem(modelData)
                    }
                }
            }

            Item { Layout.preferredHeight: 24 }
        }
    }
}
