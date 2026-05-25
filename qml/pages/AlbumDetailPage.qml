import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../components"

Item {
    id: root
    objectName: "albumDetailPage"

    property var appState
    property var helpers
    property string albumKey: ""
    property var albumDetail: {
        try { return JSON.parse(appState.itemDetailJson) } catch (e) { return null }
    }
    property var childItems: {
        try { return JSON.parse(appState.childrenJson) } catch (e) { return [] }
    }
    property var tracks: {
        var items = []
        for (var i = 0; i < childItems.length; i++) {
            var item = childItems[i]
            if (item.item_kind === "playable" && item.item_subtype === "track")
                items.push(item)
        }
        return items
    }

    signal navigateTo(string view, var key)

    Component.onCompleted: loadAlbum()
    onAlbumKeyChanged: loadAlbum()

    function scrollByPage(direction) {
        pageFlick.scrollByPage(direction)
    }

    function loadAlbum() {
        if (albumKey) {
            appState.showItemDetail(albumKey)
            appState.browseChildren(albumKey)
        }
    }

    function playAlbum() {
        if (tracks.length > 0)
            appState.preparePlayback(tracks[0].rating_key)
    }

    function trackMediaTags(item) {
        if (!item || !item.Media || !item.Media.length)
            return []
        var m = item.Media[0]
        var result = []
        if (m.audioCodec || m.audio_codec) result.push((m.audioCodec || m.audio_codec).toUpperCase())
        if (m.audioChannels || m.audio_channels) result.push((m.audioChannels || m.audio_channels) + " ch")
        return result
    }

    function trackMetaText(item) {
        if (!item || !helpers)
            return ""

        var parts = []
        var dur = helpers.formatDuration(item.duration_ms)
        if (dur)
            parts.push(dur)
        if (item.rating && item.rating > 0)
            parts.push("★ " + item.rating.toFixed(1))
        if (item.viewCount > 0)
            parts.push("Watched")

        return parts.join("  •  ")
    }

    Flickable {
        id: pageFlick
        anchors.fill: parent
        contentWidth: width
        contentHeight: albumColumn.implicitHeight + 40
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
            id: albumColumn
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 28
            anchors.top: parent.top
            anchors.topMargin: 24
            spacing: 20

            Text {
                text: root.albumDetail ? (root.albumDetail.grandparentTitle || root.albumDetail.grandparent_title || root.albumDetail.parentTitle || root.albumDetail.parent_title || "") : ""
                color: "#6b7f96"
                font.pixelSize: root.helpers ? root.helpers.sp(16) : 16
                visible: text.length > 0
                font.underline: artistHover.hovered
                HoverHandler { id: artistHover; cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    onTapped: {
                        if (root.albumDetail) {
                            var key = root.albumDetail.grandparent_rating_key || root.albumDetail.grandparentRatingKey
                                || root.albumDetail.parent_rating_key || root.albumDetail.parentRatingKey
                            if (key)
                                root.navigateTo("itemdetail", key)
                        }
                    }
                }
            }

            Text {
                text: root.albumDetail ? root.albumDetail.title || "" : "Loading..."
                color: "#eef2f7"
                font.pixelSize: root.helpers ? root.helpers.sp(28) : 28
                font.weight: Font.DemiBold
            }

            RowLayout {
                visible: root.albumDetail != null
                spacing: 24
                Layout.fillWidth: true
                Rectangle {
                    width: root.helpers ? root.helpers.dp(200) : 200
                    height: root.helpers ? root.helpers.dp(200) : 200
                    radius: root.helpers ? root.helpers.dp(14) : 14
                    color: "#1a2331"
                    border.color: "#2a3545"
                    border.width: 1
                    clip: true
                    Image {
                        anchors.fill: parent
                        source: root.albumDetail && root.helpers ? root.helpers.posterUrl(root.albumDetail) : ""
                        fillMode: Image.PreserveAspectCrop
                    }
                }
                ColumnLayout {
                    spacing: 8
                    Text {
                        text: {
                            if (!root.albumDetail) return ""
                            var parts = []
                            if (root.albumDetail.year)
                                parts.push(root.albumDetail.year + "")
                            if (root.tracks.length > 0)
                                parts.push(root.tracks.length + " tracks")
                            else if (root.albumDetail.leafCount > 0)
                                parts.push(root.albumDetail.leafCount + " tracks")
                            if (root.albumDetail.rating && root.albumDetail.rating > 0)
                                parts.push("★ " + root.albumDetail.rating.toFixed(1))
                            return parts.join("  •  ")
                        }
                        color: "#9fb0c4"
                        font.pixelSize: root.helpers ? root.helpers.sp(16) : 16
                    }
                    Flow {
                        Layout.fillWidth: true
                        spacing: 8
                        visible: !!(root.albumDetail && root.albumDetail.Genre && root.albumDetail.Genre.length > 0)
                        Repeater {
                            model: root.albumDetail ? (root.albumDetail.Genre || []) : []
                            delegate: Rectangle {
                                width: genreText.implicitWidth + (root.helpers ? root.helpers.dp(20) : 20)
                                height: root.helpers ? root.helpers.dp(28) : 28
                                radius: height / 2
                                color: "#1a2636"
                                border.color: "#2a3a50"
                                border.width: 1
                                Text {
                                    id: genreText
                                    anchors.centerIn: parent
                                    text: modelData.tag || ""
                                    color: "#b4ccde"
                                    font.pixelSize: root.helpers ? root.helpers.sp(12) : 12
                                }
                            }
                        }
                    }
                    Row {
                        spacing: 8
                        visible: root.tracks.length > 0
                        Rectangle {
                            width: root.helpers ? root.helpers.dp(100) : 100
                            height: root.helpers ? root.helpers.dp(36) : 36
                            radius: root.helpers ? root.helpers.dp(8) : 8
                            color: "#f1b66a"
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.playAlbum()
                            }
                            Text {
                                anchors.centerIn: parent
                                color: "#1d1406"
                                font.pixelSize: root.helpers ? root.helpers.sp(14) : 14
                                font.weight: Font.DemiBold
                                text: "▶  Play"
                            }
                        }
                        Rectangle {
                            width: root.helpers ? root.helpers.dp(36) : 36
                            height: root.helpers ? root.helpers.dp(36) : 36
                            radius: root.helpers ? root.helpers.dp(8) : 8
                            color: "#1c2633"
                            border.color: "#2c3949"
                            border.width: 1
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                            }
                            Text { anchors.centerIn: parent; text: "✓"; color: "#dfe6ef"; font.pixelSize: root.helpers ? root.helpers.sp(16) : 16 }
                        }
                    }
                    Text {
                        visible: !!(root.albumDetail && root.albumDetail.summary && root.albumDetail.summary.length > 0)
                        text: root.albumDetail ? (root.albumDetail.summary || "") : ""
                        color: "#8b9bb5"
                        font.pixelSize: root.helpers ? root.helpers.sp(14) : 14
                        wrapMode: Text.WordWrap
                        Layout.maximumWidth: 500
                        Layout.fillWidth: true
                        maximumLineCount: 4
                        elide: Text.ElideRight
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: "#1c2633" }

            Text {
                visible: root.tracks.length > 0
                text: "Tracks"
                color: "#eef2f7"
                font.pixelSize: root.helpers ? root.helpers.sp(22) : 22
                font.weight: Font.DemiBold
            }

            Repeater {
                model: root.tracks
                delegate: Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.helpers ? root.helpers.dp(50) : 50
                    radius: root.helpers ? root.helpers.dp(8) : 8
                    color: trackHover.hovered ? "#1a2430" : "transparent"
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: root.helpers ? root.helpers.dp(8) : 8
                        spacing: root.helpers ? root.helpers.dp(12) : 12
                        Text {
                            text: (modelData.index || modelData.trackNumber || "") + ""
                            color: "#6b7f96"
                            font.pixelSize: root.helpers ? root.helpers.sp(14) : 14
                            Layout.preferredWidth: 24
                            horizontalAlignment: Text.AlignRight
                        }
                        ColumnLayout {
                            spacing: 1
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
                                text: root.trackMetaText(modelData)
                                color: "#7f90a6"
                                font.pixelSize: root.helpers ? root.helpers.sp(11) : 11
                                visible: text.length > 0
                                elide: Text.ElideRight
                                maximumLineCount: 1
                                Layout.fillWidth: true
                            }
                        }
                        Row {
                            spacing: root.helpers ? root.helpers.dp(6) : 6
                            Layout.alignment: Qt.AlignVCenter
                            visible: root.trackMediaTags(modelData).length > 0
                            Repeater {
                                model: root.trackMediaTags(modelData)
                                delegate: Rectangle {
                                    width: tagText.implicitWidth + (root.helpers ? root.helpers.dp(14) : 14)
                                    height: root.helpers ? root.helpers.dp(22) : 22
                                    radius: root.helpers ? root.helpers.dp(4) : 4
                                    color: "#1e2218"
                                    border.color: "#3a4020"
                                    border.width: 1
                                    Text {
                                        id: tagText
                                        anchors.centerIn: parent
                                        text: modelData
                                        color: "#b4c4d6"
                                        font.pixelSize: root.helpers ? root.helpers.sp(10) : 10
                                    }
                                }
                            }
                        }
                        Text {
                            visible: modelData.viewCount > 0
                            text: "✓"
                            color: "#7eb87e"
                            font.pixelSize: root.helpers ? root.helpers.sp(14) : 14
                            font.weight: Font.DemiBold
                            Layout.alignment: Qt.AlignVCenter
                        }
                    }
                    HoverHandler { id: trackHover }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: appState.preparePlayback(modelData.rating_key)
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
