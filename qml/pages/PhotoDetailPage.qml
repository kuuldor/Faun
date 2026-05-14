import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root
    objectName: "photoDetailPage"

    property var appState
    property var helpers
    property string ratingKey: ""
    property var detail: {
        try { return JSON.parse(appState.itemDetailJson) } catch (e) { return null }
    }

    function scrollByPage(direction) {
        pageFlick.scrollByPage(direction)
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

            Image {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(
                    implicitHeight,
                    root.helpers ? root.helpers.dp(600) : 600
                )
                source: root.detail && root.helpers ? root.helpers.plexImageUrl(root.detail.thumb || root.detail.art, 1920, 1080) : ""
                fillMode: Image.PreserveAspectFit
                visible: source.length > 0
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

            Text {
                text: {
                    if (!root.detail) return ""
                    var parts = []
                    if (root.detail.year)
                        parts.push(root.detail.year + "")
                    if (root.detail.media_type)
                        parts.push(root.detail.media_type)
                    if (root.detail.contentRating)
                        parts.push(root.detail.contentRating)
                    if (root.detail.rating && root.detail.rating > 0)
                        parts.push("★ " + root.detail.rating.toFixed(1))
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
