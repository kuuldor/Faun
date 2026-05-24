import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../components"

Item {
    id: root
    objectName: "providerItemDetailPage"

    property var appState
    property var helpers
    property var itemData: ({})
    property string providerIdentifier: ""

    function scrollByPage(direction) {
        pageFlick.scrollByPage(direction)
    }

    function itemType() {
        return (itemData.item_subtype || itemData.media_type || itemData.type || "").toString()
    }

    function itemMeta() {
        var parts = []
        if (itemData.year)
            parts.push(itemData.year)
        if (helpers) {
            var duration = helpers.formatDuration(itemData.duration_ms || itemData.duration || itemData.durationMs || 0)
            if (duration)
                parts.push(duration)
        }
        var type = itemType()
        if (type)
            parts.push(type)
        if (itemData.contentRating)
            parts.push(itemData.contentRating)
        return parts.join("  •  ")
    }

    Flickable {
        id: pageFlick
        anchors.fill: parent
        contentWidth: width
        contentHeight: detailColumn.implicitHeight + (root.helpers ? root.helpers.dp(48) : 48)
        clip: true
        focus: true
        activeFocusOnTab: true
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        function scrollByPage(direction) {
            var maxY = Math.max(0, contentHeight - height)
            contentY = Math.max(0, Math.min(maxY, contentY + direction * height * 0.85))
        }

        Image {
            width: root.width
            height: root.height
            source: root.itemData && root.itemData.art && root.helpers ? root.helpers.plexImageUrl(root.itemData.art, 1920, 1080) : ""
            fillMode: Image.PreserveAspectCrop
            opacity: source != "" ? 0.20 : 0
        }

        ColumnLayout {
            id: detailColumn
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: root.helpers ? root.helpers.dp(28) : 28
            anchors.top: parent.top
            anchors.topMargin: root.helpers ? root.helpers.dp(24) : 24
            spacing: root.helpers ? root.helpers.dp(22) : 22

            RowLayout {
                Layout.fillWidth: true
                spacing: root.helpers ? root.helpers.dp(28) : 28

                Rectangle {
                    Layout.preferredWidth: root.helpers ? root.helpers.dp(220) : 220
                    Layout.preferredHeight: root.helpers ? root.helpers.dp(330) : 330
                    radius: root.helpers ? root.helpers.dp(16) : 16
                    color: "#1a2331"
                    border.color: "#2a3545"
                    border.width: 1
                    clip: true

                    Image {
                        anchors.fill: parent
                        source: root.helpers ? root.helpers.posterUrl(root.itemData) : ""
                        fillMode: Image.PreserveAspectCrop
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: root.helpers ? root.helpers.dp(10) : 10

                    Text {
                        text: root.itemData.title || root.itemData.tag || "Untitled"
                        color: "#f2f5f9"
                        font.pixelSize: root.helpers ? root.helpers.sp(28) : 28
                        font.weight: Font.DemiBold
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                    }

                    Text {
                        text: root.itemMeta()
                        color: "#9fb0c4"
                        font.pixelSize: root.helpers ? root.helpers.sp(14) : 14
                        visible: text.length > 0
                    }

                    MediaInfoTags {
                        detail: root.itemData
                        helpers: root.helpers
                        compact: true
                    }

                    Rectangle {
                        Layout.preferredWidth: root.helpers ? root.helpers.dp(132) : 132
                        Layout.preferredHeight: root.helpers ? root.helpers.dp(36) : 36
                        radius: root.helpers ? root.helpers.dp(8) : 8
                        color: "#1c2633"
                        border.color: "#2c3949"
                        border.width: 1
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.providerIdentifier.length > 0)
                                    root.appState.prepareLiveTvChannelPlayback(root.providerIdentifier, root.itemData)
                                else
                                    root.appState.showToast("Provider playback is not implemented yet")
                            }
                        }
                        Text {
                            anchors.centerIn: parent
                            text: root.providerIdentifier.length > 0 ? "▶  Play" : "Playback Soon"
                            color: "#dfe6ef"
                            font.pixelSize: root.helpers ? root.helpers.sp(13) : 13
                            font.weight: Font.DemiBold
                        }
                    }

                    Text {
                        visible: !!(root.itemData.summary && root.itemData.summary.length > 0)
                        text: root.itemData.summary || ""
                        color: "#8b9bb5"
                        font.pixelSize: root.helpers ? root.helpers.sp(13) : 13
                        Layout.maximumWidth: root.helpers ? root.helpers.dp(650) : 650
                        wrapMode: Text.WordWrap
                        maximumLineCount: 8
                        elide: Text.ElideRight
                    }
                }
            }

            Text {
                visible: !!root.itemData.key
                text: root.itemData.key || ""
                color: "#5f7187"
                font.pixelSize: root.helpers ? root.helpers.sp(12) : 12
                Layout.fillWidth: true
                wrapMode: Text.WrapAnywhere
            }
        }
    }
}
