import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../components"

Flickable {
    id: root
    objectName: "homePage"

    property var appState
    property var helpers
    property bool heroHasViewOffset: heroItem ? (heroItem.viewOffset || 0) > 0 : false
    property var hubData: []
    property var heroItem: null
    property var displayHubs: mergedHomeHubs()
    signal navigateTo(string view, var key)
    signal showHub(var hub)

    function isContinueHub(title) {
        return (title || "").toLowerCase() === "continue watching"
    }

    function isOnDeckHub(title) {
        return (title || "").toLowerCase() === "on deck"
    }

    function appendUniqueItems(target, source, seen) {
        for (var i = 0; i < source.length; i++) {
            var item = source[i]
            var key = item.rating_key || item.ratingKey || item.key || item.title || ""
            if (key.length === 0 || !seen[key]) {
                if (key.length > 0) seen[key] = true
                target.push(item)
            }
        }
    }

    function lastViewedTime(item) {
        var value = item.lastViewedAt || item.viewedAt || item.last_viewed_at || item.viewed_at || item.updatedAt || item.addedAt || 0
        if (typeof value === "string") {
            var numeric = parseInt(value)
            if (!isNaN(numeric)) return numeric
            var parsed = Date.parse(value)
            if (!isNaN(parsed)) return parsed
            return 0
        }
        return value || 0
    }

    function sortByLastViewed(items) {
        items.sort(function(a, b) {
            return lastViewedTime(b) - lastViewedTime(a)
        })
    }

    function mergedHomeHubs() {
        var result = []
        var continueHub = null
        var seen = {}

        for (var i = 0; i < hubData.length; i++) {
            var hub = hubData[i]
            var title = hub.title || ""
            var items = hub.items || []
            if (items.length === 0)
                continue

            if (isContinueHub(title) || isOnDeckHub(title)) {
                if (!continueHub) {
                    continueHub = {
                        title: "Continue Watching",
                        items: [],
                        sourceIndex: i,
                        canSeeAll: true,
                        combined: true
                    }
                    result.push(continueHub)
                } else if (isContinueHub(title)) {
                    continueHub.sourceIndex = i
                }
                appendUniqueItems(continueHub.items, items, seen)
            } else {
                var totalSize = hub.size || items.length
                var hasHubPage = hub.key && hub.key.length > 0
                var copy = {
                    title: title,
                    items: items,
                    sourceIndex: i,
                    size: totalSize,
                    canSeeAll: hasHubPage && items.length > 0
                }
                result.push(copy)
            }
        }

        if (continueHub)
            sortByLastViewed(continueHub.items)

        return result
    }

    contentWidth: width
    contentHeight: homeColumn.implicitHeight + 48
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
                id: heroTextColumn
                anchors.left: parent.left
                anchors.leftMargin: 24
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 24
                spacing: 8

                states: State {
                    name: "emptyHero"
                    when: root.heroItem === null
                    AnchorChanges {
                        target: heroTextColumn
                        anchors.top: heroTextColumn.parent.top
                        anchors.bottom: undefined
                    }
                    PropertyChanges {
                        target: heroTextColumn
                        anchors.topMargin: 24
                    }
                }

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
                    visible: root.heroItem !== null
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
                            onClicked: {
                                if (root.heroItem)
                                    appState.preparePlayback(root.heroItem.rating_key)
                            }
                        }
                        Text { anchors.centerIn: parent; color: "#1d1406"; font.pixelSize: root.helpers ? root.helpers.sp(14) : 14; font.weight: Font.DemiBold; text: root.heroHasViewOffset ? "▶  Resume" : "▶  Play" }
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
            model: root.displayHubs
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
                        visible: modelData.canSeeAll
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
                            onClicked: {
                                if (modelData.combined)
                                    root.showHub(modelData)
                                else
                                    root.navigateTo("hubdetail", modelData.sourceIndex)
                            }
                        }
                        Text { anchors.centerIn: parent; text: "See all"; color: "#9fb0c4"; font.pixelSize: root.helpers ? root.helpers.sp(12) : 12 }
                    }
                }

                Flickable {
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.helpers ? root.helpers.dp(260) : 260
                    contentWidth: listRow.implicitWidth
                    contentHeight: root.helpers ? root.helpers.dp(260) : 260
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
                                showParentTitle: true
                                onActivated: function(key) { root.navigateTo("itemdetail", key) }
                                onPlayRequested: function(key) { root.appState.preparePlayback(key) }
                            }
                        }
                    }
                }
            }
        }

        Item { Layout.preferredHeight: 24 }
    }
}
