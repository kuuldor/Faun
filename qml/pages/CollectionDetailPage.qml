import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../components"

Item {
    id: root
    objectName: "collectionDetailPage"

    property var appState
    property var helpers
    property string collectionKey: ""
    property var sourceItem: ({})
    property var detail: {
        try { return JSON.parse(appState.itemDetailJson) } catch (e) { return null }
    }
    property var displayItem: detail && detail.title ? detail : sourceItem
    property var childItems: {
        try { return JSON.parse(appState.childrenJson) } catch (e) { return [] }
    }
    property string flattenedPhotoChildrenKey: ""

    signal navigateTo(string view, var key)

    Component.onCompleted: loadCollection()
    onCollectionKeyChanged: loadCollection()
    onDisplayItemChanged: refreshPhotoChildrenMode()

    function scrollByPage(direction) {
        pageFlick.scrollByPage(direction)
    }

    function loadCollection() {
        if (collectionKey) {
            flattenedPhotoChildrenKey = ""
            appState.showItemDetail(collectionKey)
            appState.browseChildren(collectionKey)
            refreshPhotoChildrenMode()
        }
    }

    function refreshPhotoChildrenMode() {
        if (!collectionKey || flattenedPhotoChildrenKey === collectionKey || !isPhotoCollection())
            return
        flattenedPhotoChildrenKey = collectionKey
        appState.browseFlattenedPhotoChildren(collectionKey)
    }

    function isPhotoCollection() {
        if (!displayItem)
            return false
        var subtype = (displayItem.item_subtype || displayItem.media_type || displayItem.type || "").toString().toLowerCase()
        var sectionType = (displayItem.librarySectionType || displayItem.library_section_type || displayItem.viewGroup || displayItem.view_group || "").toString().toLowerCase()
        var sectionTitle = (displayItem.librarySectionTitle || displayItem.library_section_title || "").toString().toLowerCase()
        if (subtype === "photoalbum" || (subtype === "album" && (sectionType.indexOf("photo") >= 0 || sectionTitle.indexOf("photo") >= 0)))
            return true
        if (subtype === "photo") {
            var key = (displayItem.key || "").toString()
            return key.indexOf("/children") >= 0
        }
        return false
    }

    function collectionImageSource() {
        if (!displayItem || !helpers)
            return ""
        var image = displayItem.thumb || displayItem.art || ""
        if (image.length === 0)
            return ""
        return helpers.plexImageUrl(image, isPhotoCollection() ? 640 : 400, isPhotoCollection() ? 360 : 600)
    }

    function childCardHeight(item) {
        var subtype = item ? (item.item_subtype || item.media_type || item.type || "").toString().toLowerCase() : ""
        if (subtype === "photo" || subtype === "photoalbum" || isPhotoCollection())
            return 140
        return 210
    }

    function activateChild(item, key) {
        if (key && key !== "0") {
            if (isPhotoItem(item) || (isPhotoCollection() && isPlayableItem(item))) {
                appState.preparePlaybackFromItems(key, JSON.stringify(childItems))
                return
            }
            root.navigateTo("itemdetail", { ratingKey: key, sourceItem: item || {} })
            return
        }
        var ratingKey = item ? (item.rating_key || item.ratingKey || "").toString() : ""
        if (ratingKey.length > 0 && ratingKey !== "0") {
            if (isPhotoItem(item) || (isPhotoCollection() && isPlayableItem(item))) {
                appState.preparePlaybackFromItems(ratingKey, childItems)
                return
            }
            root.navigateTo("itemdetail", { ratingKey: ratingKey, sourceItem: item || {} })
        }
    }

    function playChild(item, key) {
        if (!key || key === "0")
            return
        if (isPhotoItem(item) || (isPhotoCollection() && isPlayableItem(item)))
            appState.preparePlaybackFromItems(key, JSON.stringify(childItems))
        else
            appState.preparePlayback(key)
    }

    function isPhotoItem(item) {
        if (!item)
            return false
        var subtype = (item.item_subtype || item.media_type || item.type || "").toString().toLowerCase()
        return subtype === "photo"
    }

    function isPlayableItem(item) {
        if (!item)
            return false
        var kind = (item.item_kind || "").toString().toLowerCase()
        var subtype = (item.item_subtype || item.media_type || item.type || "").toString().toLowerCase()
        return kind === "playable" || kind === "photo"
            || subtype === "movie" || subtype === "episode" || subtype === "track" || subtype === "clip" || subtype === "photo"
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
                text: root.displayItem ? root.displayItem.title || "" : "Loading..."
                color: "#eef2f7"
                font.pixelSize: root.helpers ? root.helpers.sp(28) : 28
                font.weight: Font.DemiBold
            }

            RowLayout {
                visible: root.displayItem != null && !root.isPhotoCollection()
                spacing: 24
                Layout.fillWidth: true
                Rectangle {
                    width: root.helpers ? root.helpers.dp(200) : 200
                    height: root.helpers ? root.helpers.dp(300) : 300
                    radius: root.helpers ? root.helpers.dp(14) : 14
                    color: "#1a2331"
                    border.color: "#2a3545"
                    border.width: 1
                    clip: true
                    Image {
                        anchors.fill: parent
                        source: root.collectionImageSource()
                        fillMode: Image.PreserveAspectCrop
                    }
                }
                ColumnLayout {
                    spacing: 8
                    Text {
                        text: {
                            if (!root.displayItem) return ""
                            var parts = []
                            var label = root.isPhotoCollection() ? "photos" : "items"
                            if (root.childItems.length > 0)
                                parts.push(root.childItems.length + " " + label)
                            else if (root.displayItem.leafCount > 0)
                                parts.push(root.displayItem.leafCount + " " + label)
                            if (root.displayItem.year)
                                parts.push(root.displayItem.year + "")
                            if (root.displayItem.contentRating)
                                parts.push(root.displayItem.contentRating)
                            if (root.displayItem.rating && root.displayItem.rating > 0)
                                parts.push("★ " + root.displayItem.rating.toFixed(1))
                            return parts.join("  •  ")
                        }
                        color: "#9fb0c4"
                        font.pixelSize: root.helpers ? root.helpers.sp(14) : 14
                    }
                    Flow {
                        Layout.fillWidth: true
                        spacing: 8
                        visible: !!(root.displayItem && root.displayItem.Genre && root.displayItem.Genre.length > 0)
                        Repeater {
                            model: root.displayItem ? (root.displayItem.Genre || []) : []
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
                    Text {
                        visible: !!(root.displayItem && root.displayItem.summary && root.displayItem.summary.length > 0)
                        text: root.displayItem ? (root.displayItem.summary || "") : ""
                        color: "#8b9bb5"
                        font.pixelSize: root.helpers ? root.helpers.sp(14) : 14
                        wrapMode: Text.WordWrap
                        Layout.maximumWidth: 500
                        Layout.fillWidth: true
                        maximumLineCount: 4
                        elide: Text.ElideRight
                    }
                    Item { Layout.fillHeight: true }
                }
            }

            Text {
                visible: root.isPhotoCollection() && root.childItems.length > 0
                text: root.childItems.length + " items"
                color: "#9fb0c4"
                font.pixelSize: root.helpers ? root.helpers.sp(15) : 15
            }

            Rectangle {
                visible: root.childItems.length > 0
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: "#1c2633"
            }

            Text {
                visible: root.childItems.length > 0 && !root.isPhotoCollection()
                text: "Items"
                color: "#eef2f7"
                font.pixelSize: root.helpers ? root.helpers.sp(22) : 22
                font.weight: Font.DemiBold
            }

            GridView {
                id: itemsGrid
                visible: root.childItems.length > 0
                Layout.fillWidth: true
                Layout.preferredHeight: itemsGrid.cellHeight * Math.ceil(root.childItems.length / Math.max(1, Math.floor(itemsGrid.width / itemsGrid.cellWidth)))
                model: root.childItems
                cellWidth: root.helpers ? root.helpers.dp(160) : 160
                cellHeight: root.helpers ? root.helpers.dp(274) : 274
                clip: true
                interactive: false

                delegate: PosterCard {
                    width: root.helpers ? root.helpers.dp(140) : 140
                    baseCardWidth: 140
                    baseCardHeight: root.childCardHeight(modelData)
                    baseTitleHeight: 40
                    itemData: modelData
                    helpers: root.helpers
                    onActivated: function(key) { root.activateChild(modelData, key) }
                    onPlayRequested: function(key) { root.playChild(modelData, key) }
                }
            }

            DetailDiscoveryRails {
                visible: !root.isPhotoCollection()
                appState: root.appState
                helpers: root.helpers
                onActivated: function(key, item) { root.navigateTo("itemdetail", { ratingKey: key, sourceItem: item || {} }) }
                onPlayRequested: function(key, item) { root.appState.preparePlayback(key) }
            }

            Item { Layout.preferredHeight: 24 }
        }
    }
}
