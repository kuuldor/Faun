import QtQuick
import QtQuick.Controls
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

    function scrollByPage(direction) {
        gridView.scrollByPage(direction)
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
            id: gridView
            Layout.fillWidth: true
            Layout.fillHeight: true
            model: root.contents
            cellWidth: root.helpers ? root.helpers.dp(160) : 160
            cellHeight: root.helpers ? root.helpers.dp(260) : 260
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
