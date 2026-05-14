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
    property var detail: {
        try { return JSON.parse(appState.itemDetailJson) } catch (e) { return null }
    }
    property var childItems: {
        try { return JSON.parse(appState.childrenJson) } catch (e) { return [] }
    }

    signal navigateTo(string view, var key)

    Component.onCompleted: loadCollection()
    onCollectionKeyChanged: loadCollection()

    function scrollByPage(direction) {
        pageFlick.scrollByPage(direction)
    }

    function loadCollection() {
        if (collectionKey) {
            appState.showItemDetail(collectionKey)
            appState.browseChildren(collectionKey)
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

        ColumnLayout {
            id: detailColumn
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 28
            anchors.top: parent.top
            anchors.topMargin: 24
            spacing: 20

            Text {
                text: root.detail ? root.detail.title || "" : "Loading..."
                color: "#eef2f7"
                font.pixelSize: root.helpers ? root.helpers.sp(28) : 28
                font.weight: Font.DemiBold
            }

            RowLayout {
                visible: root.detail != null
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
                        source: root.detail && root.helpers ? root.helpers.posterUrl(root.detail) : ""
                        fillMode: Image.PreserveAspectCrop
                    }
                }
                ColumnLayout {
                    spacing: 8
                    Text {
                        text: {
                            if (!root.detail) return ""
                            var parts = []
                            if (root.childItems.length > 0)
                                parts.push(root.childItems.length + " items")
                            else if (root.detail.leafCount > 0)
                                parts.push(root.detail.leafCount + " items")
                            if (root.detail.year)
                                parts.push(root.detail.year + "")
                            if (root.detail.contentRating)
                                parts.push(root.detail.contentRating)
                            if (root.detail.rating && root.detail.rating > 0)
                                parts.push("★ " + root.detail.rating.toFixed(1))
                            return parts.join("  •  ")
                        }
                        color: "#9fb0c4"
                        font.pixelSize: root.helpers ? root.helpers.sp(14) : 14
                    }
                    Flow {
                        Layout.fillWidth: true
                        spacing: 8
                        visible: root.detail && root.detail.Genre && root.detail.Genre.length > 0
                        Repeater {
                            model: root.detail ? (root.detail.Genre || []) : []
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
                        visible: root.detail && root.detail.summary && root.detail.summary.length > 0
                        text: root.detail ? root.detail.summary : ""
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

            Rectangle {
                visible: root.childItems.length > 0
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: "#1c2633"
            }

            Text {
                visible: root.childItems.length > 0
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
                    baseCardHeight: 210
                    baseTitleHeight: 40
                    itemData: modelData
                    helpers: root.helpers
                    onActivated: function(key) { root.navigateTo("itemdetail", key) }
                }
            }

            Item { Layout.preferredHeight: 24 }
        }
    }
}
