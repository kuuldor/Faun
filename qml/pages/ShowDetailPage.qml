import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../components"

Item {
    id: root
    objectName: "showDetailPage"

    property var appState
    property var helpers
    property string ratingKey: ""
    property var detail: {
        try { return JSON.parse(appState.itemDetailJson) } catch (e) { return null }
    }
    property var childItems: {
        try { return JSON.parse(appState.childrenJson) } catch (e) { return [] }
    }
    property var seasonItems: {
        var items = []
        for (var i = 0; i < childItems.length; i++) {
            var item = childItems[i]
            var key = item.key || ""
            var allLeaves = key.indexOf("allLeaves") !== -1
            if (!allLeaves && item.item_kind === "collection" && item.item_subtype === "season")
                items.push(item)
        }
        return items
    }

    signal navigateTo(string view, var key)
    signal personSelected(var person)

    function scrollByPage(direction) {
        pageFlick.scrollByPage(direction)
    }

    Component.onCompleted: loadShowChildren()
    onRatingKeyChanged: loadShowChildren()

    function loadShowChildren() {
        if (ratingKey)
            appState.browseChildren(ratingKey)
    }

    Connections {
        target: appState
        function onItemDetailJsonChanged() {
            if (root.detail && root.detail.rating_key && root.detail.rating_key.toString() === root.ratingKey.toString())
                root.appState.browseChildren(root.detail.rating_key)
        }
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
                showPlayableControls: false
            }

            CastCrewRail {
                detail: root.detail
                helpers: root.helpers
                onPersonSelected: function(person) { root.personSelected(person) }
            }

            ColumnLayout {
                visible: root.seasonItems.length > 0
                Layout.fillWidth: true
                spacing: 12
                Text { text: "Seasons"; color: "#eef2f7"; font.pixelSize: root.helpers ? root.helpers.sp(22) : 22; font.weight: Font.DemiBold }
                Flickable {
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.helpers ? root.helpers.dp(250) : 250
                    contentWidth: seasonsRow.implicitWidth
                    contentHeight: root.helpers ? root.helpers.dp(250) : 250
                    clip: true
                    Row {
                        id: seasonsRow
                        spacing: 16
                        Repeater {
                            model: root.seasonItems
                            delegate: PosterCard {
                                baseCardWidth: 140
                                baseCardHeight: 190
                                baseTitleHeight: 34
                                showSubtitle: false
                                itemData: modelData
                                helpers: root.helpers
                                onActivated: function(key) { root.navigateTo("itemdetail", key) }
                                onPlayRequested: function(key) { root.appState.preparePlayback(key) }
                            }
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
        }
    }
}
