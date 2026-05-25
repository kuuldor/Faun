import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../components"

Item {
    id: root
    objectName: "episodeDetailPage"

    property var appState
    property var helpers
    property string ratingKey: ""
    property var detail: {
        try { return JSON.parse(appState.itemDetailJson) } catch (e) { return null }
    }
    signal navigateTo(string view, var key)
    signal personSelected(var person)

    function scrollByPage(direction) {
        pageFlick.scrollByPage(direction)
    }

    function toggleWatched(key) {
        if (!key || !root.detail)
            return
        if ((root.detail.viewCount || 0) > 0)
            appState.markUnwatched(key)
        else
            appState.markWatched(key)
    }

    function episodeSubtitleTail() {
        if (!detail || !helpers)
            return ""

        var parts = []
        if (detail.episode_number)
            parts.push("Episode " + detail.episode_number)

        var dur = helpers.formatDuration(detail.duration_ms)
        if (dur)
            parts.push(dur)

        return parts.join("  •  ")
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
                text: root.detail ? (root.detail.grandparentTitle || "") : ""
                color: "#6b7f96"
                font.pixelSize: root.helpers ? root.helpers.sp(16) : 16
                visible: text.length > 0
                font.underline: showHover.hovered
                HoverHandler { id: showHover; cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    onTapped: if (root.detail && root.detail.grandparent_rating_key) root.navigateTo("itemdetail", root.detail.grandparent_rating_key)
                }
            }

            DetailHeader {
                detail: root.detail
                helpers: root.helpers
                showPlayableControls: true
                linkedSubtitleText: root.detail && root.detail.season_number ? "Season " + root.detail.season_number : ""
                linkedSubtitleKey: root.detail ? root.detail.parent_rating_key || "" : ""
                linkedSubtitleTail: root.episodeSubtitleTail()
                onLinkedSubtitleClicked: function(key) {
                    if (key)
                        root.navigateTo("itemdetail", key)
                }
                onPlayClicked: function(key) { appState.preparePlayback(key) }
                onWatchedClicked: function(key) { root.toggleWatched(key) }
            }

            CastCrewRail {
                detail: root.detail
                helpers: root.helpers
                onPersonSelected: function(person) { root.personSelected(person) }
            }

            DetailDiscoveryRails {
                appState: root.appState
                helpers: root.helpers
                onActivated: function(key, item) { root.navigateTo("itemdetail", { ratingKey: key, sourceItem: item || {} }) }
                onPlayRequested: function(key, item) { root.appState.preparePlayback(key) }
            }
        }
    }
}
