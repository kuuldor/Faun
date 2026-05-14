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
            appState.browseChildren(playlistKey)
        }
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
                visible: root.detail && root.detail.summary && root.detail.summary.length > 0
                text: root.detail ? root.detail.summary : ""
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

            GridView {
                id: itemsGrid
                visible: root.childItems.length > 0
                Layout.fillWidth: true
                Layout.preferredHeight: itemsGrid.cellHeight * Math.ceil(root.childItems.length / Math.max(1, Math.floor(itemsGrid.width / itemsGrid.cellWidth)))
                model: root.childItems
                cellWidth: root.helpers ? root.helpers.dp(160) : 160
                cellHeight: root.helpers ? root.helpers.dp(274) : 274
                clip: true
                interactive: false

                delegate: PosterCard {
                    width: root.helpers ? root.helpers.dp(140) : 140
                    baseCardWidth: 140
                    baseCardHeight: 210
                    baseTitleHeight: 40
                    itemData: modelData
                    helpers: root.helpers
                    onActivated: function(key) { root.navigateTo("itemdetail", key) }
                }
            }

            Item { Layout.preferredHeight: 24 }
        }
    }
}
