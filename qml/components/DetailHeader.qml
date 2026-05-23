import QtQuick
import QtQuick.Layouts

RowLayout {
    id: root
    property var detail: null
    property var helpers
    property bool showPlayableControls: true
    property string subtitle: ""
    property string linkedSubtitleText: ""
    property var linkedSubtitleKey: ""
    property string linkedSubtitleTail: ""

    signal playClicked(var key)
    signal watchedClicked(var key)
    signal linkedSubtitleClicked(var key)

    Layout.fillWidth: true
    spacing: 28

    function isWatched() {
        return root.detail ? (root.detail.viewCount || 0) > 0 : false
    }

    function hasProgress() {
        return root.detail ? (root.detail.viewOffset || 0) > 0 && !root.isWatched() : false
    }

    Rectangle {
        width: root.helpers ? root.helpers.dp(220) : 220
        height: root.helpers ? root.helpers.dp(330) : 330
        radius: root.helpers ? root.helpers.dp(16) : 16
        color: "#1a2331"
        border.color: "#2a3545"
        border.width: 1
        clip: true
        Image {
            anchors.fill: parent
            source: root.detail && root.helpers ? root.helpers.posterUrl(root.detail) : ""
            fillMode: Image.PreserveAspectCrop
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 10

        Text {
            text: root.detail ? (root.detail.title || "") : ""
            color: "#f2f5f9"
            font.pixelSize: root.helpers ? root.helpers.sp(28) : 28
            font.weight: Font.DemiBold
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
        }

        RowLayout {
            visible: root.linkedSubtitleText.length > 0
            Layout.fillWidth: true
            spacing: 0

            Text {
                text: root.linkedSubtitleText
                color: "#9fb0c4"
                font.pixelSize: root.helpers ? root.helpers.sp(14) : 14
                font.underline: linkedSubtitleHover.hovered

                HoverHandler { id: linkedSubtitleHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: root.linkedSubtitleClicked(root.linkedSubtitleKey) }
            }

            Text {
                text: root.linkedSubtitleTail.length > 0 ? "  •  " + root.linkedSubtitleTail : ""
                color: "#9fb0c4"
                font.pixelSize: root.helpers ? root.helpers.sp(14) : 14
            }
        }

        Text {
            visible: root.linkedSubtitleText.length === 0
            text: {
                if (root.subtitle.length > 0) return root.subtitle
                if (!root.detail || !root.helpers) return ""
                var parts = []
                if (root.detail.year) parts.push(root.detail.year + "")
                var dur = root.helpers.formatDuration(root.detail.duration_ms)
                if (dur) parts.push(dur)
                if (root.detail.contentRating) parts.push(root.detail.contentRating)
                if (root.detail.rating && root.detail.rating > 0) parts.push("★ " + root.detail.rating.toFixed(1))
                return parts.join("  •  ")
            }
            color: "#9fb0c4"
            font.pixelSize: root.helpers ? root.helpers.sp(14) : 14
        }

        MediaInfoTags {
            detail: root.detail
            helpers: root.helpers
            compact: true
        }

        Flow {
            Layout.fillWidth: true
            spacing: 8
            visible: !!(root.detail && root.detail.Genre && root.detail.Genre.length > 0)
            Repeater {
                model: root.detail ? (root.detail.Genre || []) : []
                delegate: Rectangle {
                    width: labelText.implicitWidth + (root.helpers ? root.helpers.dp(20) : 20)
                    height: root.helpers ? root.helpers.dp(28) : 28
                    radius: height / 2
                    color: "#1a2636"
                    border.color: "#2a3a50"
                    border.width: 1
                    Text {
                        id: labelText
                        anchors.centerIn: parent
                        text: modelData.tag || ""
                        color: "#b4ccde"
                        font.pixelSize: root.helpers ? root.helpers.sp(12) : 12
                    }
                }
            }
        }

        Text {
            visible: !!(root.detail && root.detail.Director && root.detail.Director.length > 0)
            text: {
                if (!root.detail || !root.detail.Director) return ""
                var names = []
                for (var i = 0; i < root.detail.Director.length; i++)
                    names.push(root.detail.Director[i].tag)
                return "Directed by " + names.join(", ")
            }
            color: "#9fb0c4"
            font.pixelSize: root.helpers ? root.helpers.sp(13) : 13
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
        }

        Text {
            visible: !!(root.detail && root.detail.studio && root.detail.studio.length > 0)
            text: root.detail ? (root.detail.studio || "") : ""
            color: "#6b7f96"
            font.pixelSize: root.helpers ? root.helpers.sp(13) : 13
        }

        Row {
            id: playRow
            spacing: 8
            visible: root.detail != null && root.showPlayableControls
            property bool hasViewOffset: root.detail ? (root.detail.viewOffset || 0) > 0 : false

            Rectangle {
                width: root.helpers ? root.helpers.dp(100) : 100
                height: root.helpers ? root.helpers.dp(36) : 36
                radius: root.helpers ? root.helpers.dp(8) : 8
                color: "#f1b66a"
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (root.detail && root.detail.rating_key)
                            root.playClicked(root.detail.rating_key)
                    }
                }
                Text {
                    anchors.centerIn: parent
                    color: "#1d1406"
                    font.pixelSize: root.helpers ? root.helpers.sp(14) : 14
                    font.weight: Font.DemiBold
                    text: playRow.hasViewOffset ? "▶  Resume" : "▶  Play"
                }
            }
            Rectangle {
                width: root.helpers ? root.helpers.dp(root.isWatched() ? 104 : 126) : (root.isWatched() ? 104 : 126)
                height: root.helpers ? root.helpers.dp(36) : 36
                radius: root.helpers ? root.helpers.dp(8) : 8
                color: root.isWatched() ? "#24391f" : "#1c2633"
                border.color: root.isWatched() ? "#6fab6f" : "#2c3949"
                border.width: 1
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.watchedClicked(root.detail ? root.detail.rating_key : "")
                }
                Text {
                    anchors.centerIn: parent
                    text: root.isWatched() ? "✓  Watched" : "✓  Mark Watched"
                    color: root.isWatched() ? "#9fda9f" : "#dfe6ef"
                    font.pixelSize: root.helpers ? root.helpers.sp(13) : 13
                    font.weight: root.isWatched() ? Font.DemiBold : Font.Normal
                }
            }
        }

        Text {
            visible: !!(root.detail && root.detail.summary && root.detail.summary.length > 0)
            text: root.detail ? (root.detail.summary || "") : ""
            color: "#8b9bb5"
            font.pixelSize: root.helpers ? root.helpers.sp(13) : 13
            Layout.maximumWidth: root.helpers ? root.helpers.dp(600) : 600
            wrapMode: Text.WordWrap
            maximumLineCount: 6
            elide: Text.ElideRight
            Layout.topMargin: 4
        }
    }
}
