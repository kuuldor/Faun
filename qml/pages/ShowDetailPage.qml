import QtQuick
import QtQuick.Layouts
import "../components"

Item {
    id: root
    objectName: "showDetailPage"

    property var appState
    property var helpers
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

    Component.onCompleted: {
        if (detail && detail.rating_key)
            appState.browseChildren(detail.rating_key)
    }

    Connections {
        target: appState
        function onItemDetailJsonChanged() {
            if (root.detail && root.detail.rating_key)
                root.appState.browseChildren(root.detail.rating_key)
        }
    }

    Flickable {
        anchors.fill: parent
        contentWidth: width
        contentHeight: detailColumn.implicitHeight + 40
        clip: true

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
                    Layout.preferredHeight: root.helpers ? root.helpers.dp(220) : 220
                    contentWidth: seasonsRow.implicitWidth
                    contentHeight: root.helpers ? root.helpers.dp(220) : 220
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
                                itemData: modelData
                                helpers: root.helpers
                                onActivated: function(key) { root.navigateTo("itemdetail", key) }
                            }
                        }
                    }
                }
            }
        }
    }
}
