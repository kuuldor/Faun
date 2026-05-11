import QtQuick
import QtQuick.Layouts
import "../components"

Item {
    id: root
    objectName: "sectionDetailPage"

    property var appState
    property var helpers
    property string sectionKey: ""
    signal navigateTo(string view, var key)

    property var contents: {
        try { return JSON.parse(appState.sectionContentsJson) } catch (e) { return [] }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: 24
        anchors.leftMargin: 24
        spacing: 16

        Text {
            text: "Library"
            color: "#eef2f7"
            font.pixelSize: root.helpers ? root.helpers.sp(24) : 24
            font.weight: Font.DemiBold
        }

        GridView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            model: root.contents
            cellWidth: root.helpers ? root.helpers.dp(160) : 160
            cellHeight: root.helpers ? root.helpers.dp(260) : 260
            clip: true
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
    }
}
