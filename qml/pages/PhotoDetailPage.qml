import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root
    objectName: "photoDetailPage"

    property var appState
    property var helpers
    property string ratingKey: ""
    property var sourceItem: ({})
    property var detail: {
        try { return JSON.parse(appState.itemDetailJson) } catch (e) { return null }
    }
    property var displayItem: detail && detail.title ? detail : sourceItem

    function scrollByPage(direction) {
        pageFlick.scrollByPage(direction)
    }

    function photoImageSource() {
        if (!displayItem || !helpers)
            return ""
        var path = displayItem.art || displayItem.thumb || ""
        if (path.length === 0 && displayItem.Media && displayItem.Media.length > 0) {
            var media = displayItem.Media[0]
            if (media.Part && media.Part.length > 0)
                path = media.Part[0].key || ""
        }
        return path.length > 0 ? helpers.plexImageUrl(path, 1920, 1080) : ""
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
                text: root.displayItem ? root.displayItem.title || "" : "Loading..."
                color: "#eef2f7"
                font.pixelSize: root.helpers ? root.helpers.sp(28) : 28
                font.weight: Font.DemiBold
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(pageFlick.height - (root.helpers ? root.helpers.dp(140) : 140), root.helpers ? root.helpers.dp(720) : 720)
                color: "#090d13"
                border.color: "#1c2633"
                border.width: 1
                clip: true

                Image {
                    anchors.fill: parent
                    anchors.margins: root.helpers ? root.helpers.dp(10) : 10
                    source: root.photoImageSource()
                    fillMode: Image.PreserveAspectFit
                    visible: source.length > 0
                }
            }

            Text {
                visible: !!(root.displayItem && root.displayItem.summary && root.displayItem.summary.length > 0)
                text: root.displayItem ? (root.displayItem.summary || "") : ""
                color: "#8b9bb5"
                font.pixelSize: root.helpers ? root.helpers.sp(14) : 14
                wrapMode: Text.WordWrap
                Layout.maximumWidth: root.helpers ? root.helpers.dp(600) : 600
                Layout.fillWidth: true
            }

            Text {
                text: {
                    if (!root.displayItem) return ""
                    var parts = []
                    if (root.displayItem.year)
                        parts.push(root.displayItem.year + "")
                    if (root.displayItem.media_type)
                        parts.push(root.displayItem.media_type)
                    if (root.displayItem.contentRating)
                        parts.push(root.displayItem.contentRating)
                    if (root.displayItem.rating && root.displayItem.rating > 0)
                        parts.push("★ " + root.displayItem.rating.toFixed(1))
                    return parts.join("  •  ")
                }
                color: "#7f8fa3"
                font.pixelSize: root.helpers ? root.helpers.sp(13) : 13
                visible: text.length > 0
            }

            Item { Layout.preferredHeight: 24 }
        }
    }
}
