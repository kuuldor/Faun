import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root
    objectName: "seasonDetailPage"

    property var appState
    property var helpers
    property string seasonKey: ""
    property var seasonDetail: {
        try { return JSON.parse(appState.itemDetailJson) } catch (e) { return null }
    }
    property var childItems: {
        try { return JSON.parse(appState.childrenJson) } catch (e) { return [] }
    }
    property var episodes: {
        var items = []
        for (var i = 0; i < childItems.length; i++) {
            var item = childItems[i]
            if (item.item_kind === "playable" && item.item_subtype === "episode")
                items.push(item)
        }
        return items
    }

    signal navigateTo(string view, var key)

    Component.onCompleted: loadSeason()
    onSeasonKeyChanged: loadSeason()

    function scrollByPage(direction) {
        pageFlick.scrollByPage(direction)
    }

    function loadSeason() {
        if (seasonKey) {
            appState.showItemDetail(seasonKey)
            appState.browseChildren(seasonKey)
        }
    }

    Flickable {
        id: pageFlick
        anchors.fill: parent
        contentWidth: width
        contentHeight: seasonColumn.implicitHeight + 40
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
            id: seasonColumn
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 28
            anchors.top: parent.top
            anchors.topMargin: 24
            spacing: 20

            Text {
                text: root.seasonDetail ? root.seasonDetail.parentTitle || "" : ""
                color: "#6b7f96"
                font.pixelSize: root.helpers ? root.helpers.sp(16) : 16
                visible: text.length > 0
                font.underline: showLinkHover.hovered
                HoverHandler { id: showLinkHover; cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    onTapped: if (root.seasonDetail && root.seasonDetail.parent_rating_key) root.navigateTo("itemdetail", root.seasonDetail.parent_rating_key)
                }
            }

            Text {
                text: root.seasonDetail ? root.seasonDetail.title || "" : "Loading..."
                color: "#eef2f7"
                font.pixelSize: root.helpers ? root.helpers.sp(28) : 28
                font.weight: Font.DemiBold
            }

            RowLayout {
                visible: root.seasonDetail != null
                spacing: 24
                Layout.fillWidth: true
                Rectangle {
                    width: root.helpers ? root.helpers.dp(160) : 160
                    height: root.helpers ? root.helpers.dp(240) : 240
                    radius: root.helpers ? root.helpers.dp(14) : 14
                    color: "#1a2331"
                    border.color: "#2a3545"
                    border.width: 1
                    clip: true
                    Image {
                        anchors.fill: parent
                        source: root.seasonDetail && root.seasonDetail.thumb && root.helpers ? root.helpers.plexImageUrl(root.seasonDetail.thumb, 320, 480) : ""
                        fillMode: Image.PreserveAspectCrop
                    }
                }
                ColumnLayout {
                    spacing: 8
                    Text {
                        text: root.seasonDetail ? (root.seasonDetail.leafCount || root.episodes.length || 0) + " episodes" : ""
                        color: "#9fb0c4"
                        font.pixelSize: root.helpers ? root.helpers.sp(16) : 16
                    }
                    Text {
                        visible: root.seasonDetail && root.seasonDetail.summary && root.seasonDetail.summary.length > 0
                        text: root.seasonDetail ? root.seasonDetail.summary : ""
                        color: "#8b9bb5"
                        font.pixelSize: root.helpers ? root.helpers.sp(15) : 15
                        wrapMode: Text.WordWrap
                        Layout.maximumWidth: 500
                        Layout.fillWidth: true
                        maximumLineCount: 4
                        elide: Text.ElideRight
                    }
                    Item { Layout.fillHeight: true }
                }
            }

            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: "#1c2633" }
            Text { text: "Episodes"; color: "#eef2f7"; font.pixelSize: root.helpers ? root.helpers.sp(22) : 22; font.weight: Font.DemiBold }

            Repeater {
                model: root.episodes
                delegate: Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.helpers ? root.helpers.dp(90) : 90
                    radius: root.helpers ? root.helpers.dp(10) : 10
                    color: epHover.hovered ? "#1a2430" : "transparent"
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 14
                        Text {
                            text: modelData.episode_number || modelData.index || ""
                            color: "#6b7f96"
                            font.pixelSize: root.helpers ? root.helpers.sp(18) : 18
                            Layout.preferredWidth: 28
                            horizontalAlignment: Text.AlignRight
                        }
                        Rectangle {
                            width: root.helpers ? root.helpers.dp(100) : 100
                            height: root.helpers ? root.helpers.dp(60) : 60
                            radius: root.helpers ? root.helpers.dp(8) : 8
                            color: "#0f1621"
                            clip: true
                            Image {
                                anchors.fill: parent
                                source: modelData.thumb && root.helpers ? root.helpers.plexImageUrl(modelData.thumb, 200, 120) : ""
                                fillMode: Image.PreserveAspectCrop
                            }
                        }
                        ColumnLayout {
                            spacing: 4
                            Layout.fillWidth: true
                            Text {
                                text: modelData.title || ""
                                color: "#dbe3ed"
                                font.pixelSize: root.helpers ? root.helpers.sp(15) : 15
                                elide: Text.ElideRight
                                maximumLineCount: 1
                                Layout.fillWidth: true
                            }
                            RowLayout {
                                spacing: 12
                                Text {
                                    text: root.helpers ? root.helpers.formatDuration(modelData.duration_ms) : ""
                                    color: "#6b7f96"
                                    font.pixelSize: root.helpers ? root.helpers.sp(12) : 12
                                    visible: modelData.duration_ms > 0
                                }
                                Text { visible: modelData.viewCount > 0; text: "✓"; color: "#7eb87e"; font.pixelSize: root.helpers ? root.helpers.sp(12) : 12 }
                            }
                        }
                    }
                    HoverHandler { id: epHover }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.navigateTo("itemdetail", modelData.rating_key)
                    }
                }
            }

            Item { Layout.preferredHeight: 24 }
        }
    }
}
