import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root

    property string title: ""
    property var items: []
    property var helpers
    property int baseCardWidth: 150
    property int baseCardHeight: 210
    property int baseTitleHeight: 44
    property int railHeight: 265
    property bool hideWhenEmpty: true
    property bool showParentTitle: false

    signal activated(var key, var item)
    signal playRequested(var key, var item)

    Layout.fillWidth: true
    spacing: 14
    visible: !hideWhenEmpty || items.length > 0

    Text {
        visible: root.title.length > 0
        text: root.title
        color: "#eef2f7"
        font.pixelSize: root.helpers ? root.helpers.sp(22) : 22
        font.weight: Font.DemiBold
    }

    Flickable {
        Layout.fillWidth: true
        Layout.preferredHeight: root.helpers ? root.helpers.dp(root.railHeight) : root.railHeight
        contentWidth: railRow.implicitWidth
        contentHeight: root.helpers ? root.helpers.dp(root.railHeight) : root.railHeight
        clip: true
        interactive: true

        Row {
            id: railRow
            spacing: 16

            Repeater {
                model: root.items

                delegate: PosterCard {
                    itemData: modelData
                    helpers: root.helpers
                    baseCardWidth: root.baseCardWidth
                    baseCardHeight: root.baseCardHeight
                    baseTitleHeight: root.baseTitleHeight
                    showParentTitle: root.showParentTitle
                    onActivated: function(key) { root.activated(key, modelData) }
                    onPlayRequested: function(key) { root.playRequested(key, modelData) }
                }
            }
        }
    }
}
