import QtQuick
import QtQuick.Controls
import ".."

Item {
    id: root

    property var state
    property var helpers

    signal itemActivated(var item, var key)

    function scrollByPage(direction) {
        libraryGrid.scrollByPage(direction)
    }

    function scrollToIndex(label) {
        for (var i = 0; i < state.contents.length; i++) {
            if (state.itemFirstChar(state.contents[i]) === label) {
                libraryGrid.positionViewAtIndex(i, GridView.Beginning)
                return
            }
        }
    }

    Connections {
        target: root.state
        function onIndexScrollRequested(label) { root.scrollToIndex(label) }
    }

    GridView {
        id: libraryGrid
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: quickIndexColumn.visible ? quickIndexColumn.left : parent.right
        anchors.rightMargin: quickIndexColumn.visible ? (root.helpers ? root.helpers.dp(10) : 10) : 0
        model: root.state.contents || []
        cellWidth: root.helpers ? root.helpers.dp(168) : 168
        cellHeight: root.helpers ? root.helpers.dp(268) : 268
        clip: true
        focus: true
        activeFocusOnTab: true
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        function scrollByPage(direction) {
            var maxY = Math.max(0, contentHeight - height)
            contentY = Math.max(0, Math.min(maxY, contentY + direction * height * 0.85))
        }

        delegate: PosterCard {
            width: root.helpers ? root.helpers.dp(140) : 140
            baseCardWidth: 140
            baseCardHeight: modelData.media_type === "artist" || modelData.media_type === "album" ? 170 : 210
            baseTitleHeight: 44
            itemData: modelData
            helpers: root.helpers
            showParentTitle: true
            onActivated: function(key) { root.itemActivated(modelData, key) }
        }
    }

    Column {
        id: quickIndexColumn
        visible: root.state.titleSortActive && root.state.quickIndex.length > 1
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: root.helpers ? root.helpers.dp(22) : 22
        spacing: 3

        Repeater {
            model: root.state.quickIndex

            delegate: Text {
                text: modelData
                color: quickHover.hovered ? "#f1b66a" : "#7f8fa3"
                font.pixelSize: root.helpers ? root.helpers.sp(11) : 11
                horizontalAlignment: Text.AlignHCenter
                width: root.helpers ? root.helpers.dp(22) : 22
                HoverHandler { id: quickHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: root.state.scrollToIndex(modelData) }
            }
        }
    }
}
