import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../components"

Item {
    id: root
    objectName: "movieDetailPage"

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

        Image {
            width: root.width
            height: root.height
            source: root.detail && root.detail.art && root.helpers ? root.helpers.plexImageUrl(root.detail.art, 1920, 1080) : ""
            fillMode: Image.PreserveAspectCrop
            opacity: source != "" ? 0.25 : 0
        }

        ColumnLayout {
            id: detailColumn
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 28
            anchors.top: parent.top
            anchors.topMargin: 24
            spacing: 24

            DetailHeader {
                detail: root.detail
                helpers: root.helpers
                showPlayableControls: true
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
