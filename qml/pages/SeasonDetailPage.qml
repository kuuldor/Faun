import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../components"

Item {
    id: root
    objectName: "seasonDetailPage"

    property var appState
    property var helpers
    property string seasonKey: ""
    property string episodeViewMode: "grid"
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

    function episodeDateText(item) {
        if (!item)
            return ""

        var value = item.originallyAvailableAt || item.originally_available_at || ""
        if (value.length >= 10)
            return value.substring(0, 10)

        return ""
    }

    function episodeMetaText(item) {
        if (!item || !helpers)
            return ""

        var parts = []
        var date = episodeDateText(item)
        var duration = helpers.formatDuration(item.duration_ms)

        if (date)
            parts.push(date)
        if (duration)
            parts.push(duration)
        if (item.contentRating)
            parts.push(item.contentRating)
        if (item.rating && item.rating > 0)
            parts.push("★ " + item.rating.toFixed(1))
        if (item.viewCount > 0)
            parts.push("Watched")

        return parts.join("  •  ")
    }

    function nextEpisode() {
        if (episodes.length === 0)
            return null

        for (var i = 0; i < episodes.length; i++) {
            if ((episodes[i].viewOffset || 0) > 0)
                return episodes[i]
        }

        for (var j = 0; j < episodes.length; j++) {
            if ((episodes[j].viewCount || 0) <= 0)
                return episodes[j]
        }

        return episodes[0]
    }

    function playNextEpisode() {
        var episode = nextEpisode()
        if (!episode)
            return
        var key = episode.rating_key || episode.ratingKey || ""
        if (key)
            appState.preparePlayback(key)
    }

    function episodeProgressRatio(item) {
        if (!item || (item.viewCount || 0) > 0)
            return 0
        var offset = Number(item.viewOffset || item.view_offset || 0)
        var duration = Number(item.duration_ms || item.duration || item.durationMs || 0)
        if (!isFinite(offset) || !isFinite(duration) || offset <= 0 || duration <= 0)
            return 0
        return Math.max(0, Math.min(1, offset / duration))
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
                    Layout.preferredHeight: root.helpers ? root.helpers.dp(240) : 240
                    spacing: 8
                    Text {
                        text: root.seasonDetail ? (root.seasonDetail.leafCount || root.episodes.length || 0) + " episodes" : ""
                        color: "#9fb0c4"
                        font.pixelSize: root.helpers ? root.helpers.sp(16) : 16
                    }
                    Text {
                        visible: !!(root.seasonDetail && root.seasonDetail.summary && root.seasonDetail.summary.length > 0)
                        text: root.seasonDetail ? (root.seasonDetail.summary || "") : ""
                        color: "#8b9bb5"
                        font.pixelSize: root.helpers ? root.helpers.sp(15) : 15
                        wrapMode: Text.WordWrap
                        Layout.maximumWidth: 500
                        Layout.fillWidth: true
                        maximumLineCount: 4
                        elide: Text.ElideRight
                    }
                    Item { Layout.fillHeight: true }
                    Rectangle {
                        visible: root.episodes.length > 0
                        width: root.helpers ? root.helpers.dp(148) : 148
                        height: root.helpers ? root.helpers.dp(36) : 36
                        radius: root.helpers ? root.helpers.dp(8) : 8
                        color: "#f1b66a"
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.playNextEpisode()
                        }
                        Text {
                            anchors.centerIn: parent
                            color: "#1d1406"
                            font.pixelSize: root.helpers ? root.helpers.sp(14) : 14
                            font.weight: Font.DemiBold
                            text: "▶  Next Episode"
                        }
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: "#1c2633" }

            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Text {
                    text: "Episodes"
                    color: "#eef2f7"
                    font.pixelSize: root.helpers ? root.helpers.sp(22) : 22
                    font.weight: Font.DemiBold
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    width: root.helpers ? root.helpers.dp(38) : 38
                    height: root.helpers ? root.helpers.dp(32) : 32
                    radius: root.helpers ? root.helpers.dp(6) : 6
                    color: viewModeHover.hovered || viewModeMenu.opened ? "#26354a" : "#121923"
                    border.color: viewModeMenu.opened ? "#4a6580" : "#2a3545"
                    border.width: 1

                    Item {
                        anchors.centerIn: parent
                        width: root.helpers ? root.helpers.dp(18) : 18
                        height: root.helpers ? root.helpers.dp(14) : 14

                        Repeater {
                            model: root.episodeViewMode === "grid" ? 6 : 3
                            delegate: Rectangle {
                                width: root.episodeViewMode === "grid" ? (root.helpers ? root.helpers.dp(4) : 4) : parent.width
                                height: root.episodeViewMode === "grid" ? (root.helpers ? root.helpers.dp(4) : 4) : (root.helpers ? root.helpers.dp(2) : 2)
                                x: root.episodeViewMode === "grid" ? (index % 3) * (root.helpers ? root.helpers.dp(7) : 7) : 0
                                y: root.episodeViewMode === "grid" ? Math.floor(index / 3) * (root.helpers ? root.helpers.dp(8) : 8) : index * (root.helpers ? root.helpers.dp(6) : 6)
                                radius: root.episodeViewMode === "grid" ? (root.helpers ? root.helpers.dp(1) : 1) : height / 2
                                color: "#dbe3ed"
                            }
                        }
                    }

                    HoverHandler { id: viewModeHover; cursorShape: Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: viewModeMenu.open()
                    }

                    Menu {
                        id: viewModeMenu
                        y: parent.height + 4

                        MenuItem {
                            property bool selected: root.episodeViewMode === "grid"
                            text: "Grid"
                            contentItem: Row {
                                spacing: root.helpers ? root.helpers.dp(8) : 8
                                Text {
                                    width: root.helpers ? root.helpers.dp(14) : 14
                                    text: parent.parent.selected ? "✓" : ""
                                    color: "#d7dde6"
                                    font.pixelSize: root.helpers ? root.helpers.sp(13) : 13
                                    verticalAlignment: Text.AlignVCenter
                                }
                                Text {
                                    text: parent.parent.text
                                    color: "#d7dde6"
                                    font.pixelSize: root.helpers ? root.helpers.sp(13) : 13
                                    verticalAlignment: Text.AlignVCenter
                                }
                            }
                            onTriggered: root.episodeViewMode = "grid"
                        }

                        MenuItem {
                            property bool selected: root.episodeViewMode === "list"
                            text: "List"
                            contentItem: Row {
                                spacing: root.helpers ? root.helpers.dp(8) : 8
                                Text {
                                    width: root.helpers ? root.helpers.dp(14) : 14
                                    text: parent.parent.selected ? "✓" : ""
                                    color: "#d7dde6"
                                    font.pixelSize: root.helpers ? root.helpers.sp(13) : 13
                                    verticalAlignment: Text.AlignVCenter
                                }
                                Text {
                                    text: parent.parent.text
                                    color: "#d7dde6"
                                    font.pixelSize: root.helpers ? root.helpers.sp(13) : 13
                                    verticalAlignment: Text.AlignVCenter
                                }
                            }
                            onTriggered: root.episodeViewMode = "list"
                        }
                    }
                }
            }

            Repeater {
                model: root.episodes
                delegate: Rectangle {
                    visible: root.episodeViewMode === "list"
                    Layout.fillWidth: true
                    Layout.preferredHeight: visible ? (root.helpers ? root.helpers.dp(118) : 118) : 0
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
                            width: root.helpers ? root.helpers.dp(132) : 132
                            height: root.helpers ? root.helpers.dp(78) : 78
                            radius: root.helpers ? root.helpers.dp(8) : 8
                            color: "#0f1621"
                            clip: true
                            Image {
                                anchors.fill: parent
                                source: modelData.thumb && root.helpers ? root.helpers.plexImageUrl(modelData.thumb, 200, 120) : ""
                                fillMode: Image.PreserveAspectCrop
                            }
                            Rectangle {
                                visible: modelData.viewCount > 0
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.margins: root.helpers ? root.helpers.dp(6) : 6
                                width: root.helpers ? root.helpers.dp(22) : 22
                                height: width
                                radius: width / 2
                                color: "#24391f"
                                border.color: "#6fab6f"
                                border.width: 1
                                Text {
                                    anchors.centerIn: parent
                                    text: "✓"
                                    color: "#9fda9f"
                                    font.pixelSize: root.helpers ? root.helpers.sp(12) : 12
                                    font.weight: Font.DemiBold
                                }
                            }
                            Rectangle {
                                visible: root.episodeProgressRatio(modelData) > 0
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: root.helpers ? root.helpers.dp(3) : 3
                                color: "#283242"
                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: parent.width * root.episodeProgressRatio(modelData)
                                    color: "#f1b66a"
                                }
                            }
                        }
                        ColumnLayout {
                            spacing: 4
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            Text {
                                text: modelData.title || ""
                                color: "#dbe3ed"
                                font.pixelSize: root.helpers ? root.helpers.sp(16) : 16
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                                maximumLineCount: 1
                                Layout.fillWidth: true
                            }
                            Text {
                                text: root.episodeMetaText(modelData)
                                color: "#7f90a6"
                                font.pixelSize: root.helpers ? root.helpers.sp(12) : 12
                                visible: text.length > 0
                                elide: Text.ElideRight
                                maximumLineCount: 1
                                Layout.fillWidth: true
                            }
                            Text {
                                text: modelData.summary || ""
                                color: "#95a3b7"
                                font.pixelSize: root.helpers ? root.helpers.sp(13) : 13
                                visible: text.length > 0
                                wrapMode: Text.WordWrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                                Layout.fillWidth: true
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

            GridLayout {
                id: episodeGrid
                visible: root.episodeViewMode === "grid"
                Layout.fillWidth: true
                columns: Math.max(2, Math.floor(seasonColumn.width / (root.helpers ? root.helpers.dp(220) : 220)))
                columnSpacing: root.helpers ? root.helpers.dp(16) : 16
                rowSpacing: root.helpers ? root.helpers.dp(20) : 20

                Repeater {
                    model: root.episodes
                    delegate: Rectangle {
                        property real cellWidth: root.helpers ? root.helpers.dp(204) : 204

                        Layout.preferredWidth: cellWidth
                        Layout.preferredHeight: cellWidth * 9 / 16 + (root.helpers ? root.helpers.dp(70) : 70)
                        radius: root.helpers ? root.helpers.dp(10) : 10
                        color: gridHover.hovered ? "#1a2430" : "transparent"

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: root.helpers ? root.helpers.dp(8) : 8
                            spacing: 8

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: (parent.width - (root.helpers ? root.helpers.dp(16) : 16)) * 9 / 16
                                radius: root.helpers ? root.helpers.dp(8) : 8
                                color: "#0f1621"
                                clip: true

                                Image {
                                    anchors.fill: parent
                                    source: modelData.thumb && root.helpers ? root.helpers.plexImageUrl(modelData.thumb, 360, 204) : ""
                                    fillMode: Image.PreserveAspectCrop
                                }

                                Rectangle {
                                    visible: root.episodeProgressRatio(modelData) > 0
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    height: root.helpers ? root.helpers.dp(3) : 3
                                    color: "#283242"
                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        width: parent.width * root.episodeProgressRatio(modelData)
                                        color: "#f1b66a"
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Text {
                                    text: modelData.episode_number || modelData.index || ""
                                    color: "#8fa0b4"
                                    font.pixelSize: root.helpers ? root.helpers.sp(11) : 11
                                    Layout.preferredWidth: root.helpers ? root.helpers.dp(24) : 24
                                    horizontalAlignment: Text.AlignRight
                                }

                                Text {
                                    text: modelData.title || ""
                                    color: "#8fa0b4"
                                    font.pixelSize: root.helpers ? root.helpers.sp(11) : 11
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                    Layout.fillWidth: true
                                }

                                Text {
                                    visible: modelData.viewCount > 0
                                    text: "✓"
                                    color: "#7eb87e"
                                    font.pixelSize: root.helpers ? root.helpers.sp(14) : 14
                                    font.weight: Font.DemiBold
                                }
                            }
                        }

                        HoverHandler { id: gridHover }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.navigateTo("itemdetail", modelData.rating_key)
                        }
                    }
                }
            }

            DetailDiscoveryRails {
                appState: root.appState
                helpers: root.helpers
                onActivated: function(key, item) { root.navigateTo("itemdetail", { ratingKey: key, sourceItem: item || {} }) }
                onPlayRequested: function(key, item) { root.appState.preparePlayback(key) }
            }

            Item { Layout.preferredHeight: 24 }
        }
    }
}
