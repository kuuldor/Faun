import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../components"

Item {
    id: root
    objectName: "episodeDetailPage"

    property var appState
    property var helpers
    property var detail: {
        try { return JSON.parse(appState.itemDetailJson) } catch (e) { return null }
    }
    signal navigateTo(string view, var key)
    signal personSelected(var person)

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
                subtitle: {
                    if (!root.detail || !root.helpers) return ""
                    var parts = []
                    var ep = root.helpers.formatEpisodeInfo(root.detail)
                    if (ep) parts.push(ep)
                    var dur = root.helpers.formatDuration(root.detail.duration_ms)
                    if (dur) parts.push(dur)
                    return parts.join("  •  ")
                }
                onPlayClicked: function(key) { appState.preparePlayback(key) }
                onWatchedClicked: function(key) { console.log("Watched", key) }
            }

            CastCrewRail {
                detail: root.detail
                helpers: root.helpers
                onPersonSelected: function(person) { root.personSelected(person) }
            }

            MediaInfoTags { detail: root.detail; helpers: root.helpers }
        }
    }
}
