import QtQuick
import QtQuick.Controls
import ".."

Item {
    id: root

    property var state
    property var helpers
    property int quickIndexRowHeight: helpers ? helpers.dp(15) : 15
    property real scrollTrackTop: libraryGrid.y + (verticalScrollBar.height > 0 ? verticalScrollBar.y : 0)
    property real scrollTrackHeight: Math.max(0, verticalScrollBar.height > 0 ? verticalScrollBar.height : libraryGrid.height)
    property var visibleQuickIndex: compactQuickIndex()

    signal itemActivated(var item, var key)

    function indexLabelRank(label) {
        if (label === "#")
            return 0
        if (label.length === 1 && label >= "A" && label <= "Z")
            return label.charCodeAt(0) - "A".charCodeAt(0) + 1
        return 1000
    }

    function sortedIndexLabels(labels) {
        var result = labels.slice()
        result.sort(function(a, b) {
            var rankA = indexLabelRank(a)
            var rankB = indexLabelRank(b)
            if (rankA !== rankB)
                return rankA - rankB
            return a.localeCompare(b)
        })
        return result
    }

    function compactQuickIndex() {
        var source = sortedIndexLabels(state ? state.quickIndex || [] : [])
        if (source.length <= 1)
            return source

        var available = scrollTrackHeight
        var maxItems = Math.max(1, Math.floor(available / quickIndexRowHeight))
        if (source.length <= maxItems)
            return source

        if (maxItems === 1)
            return [source[0]]

        var counts = {}
        var contents = state ? state.contents || [] : []
        for (var c = 0; c < contents.length; c++) {
            var charLabel = state.itemFirstChar(contents[c])
            counts[charLabel] = (counts[charLabel] || 0) + 1
        }

        var selected = {}
        selected[source[0]] = true
        selected[source[source.length - 1]] = true

        while (Object.keys(selected).length < maxItems) {
            var bestLabel = ""
            var bestScore = -1
            var bestIndex = -1

            for (var i = 0; i < source.length; i++) {
                var label = source[i]
                if (selected[label])
                    continue

                var nearest = source.length
                for (var j = 0; j < source.length; j++) {
                    if (selected[source[j]])
                        nearest = Math.min(nearest, Math.abs(i - j))
                }

                var score = (counts[label] || 1) * Math.max(1, nearest)
                if (score > bestScore || (score === bestScore && i < bestIndex)) {
                    bestLabel = label
                    bestScore = score
                    bestIndex = i
                }
            }

            if (bestLabel.length === 0)
                break
            selected[bestLabel] = true
        }

        var result = []
        for (var r = 0; r < source.length; r++) {
            if (selected[source[r]])
                result.push(source[r])
        }
        return sortedIndexLabels(result)
    }

    function scrollByPage(direction) {
        libraryGrid.scrollByPage(direction)
    }

    function scrollToIndex(label) {
        if (!state)
            return

        var columns = Math.max(1, Math.floor(libraryGrid.width / libraryGrid.cellWidth))
        for (var i = 0; i < state.contents.length; i++) {
            if (state.itemFirstChar(state.contents[i]) === label) {
                var rowIndex = Math.floor(i / columns) * columns
                libraryGrid.positionViewAtIndex(rowIndex, GridView.Beginning)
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
        cellHeight: root.helpers ? root.helpers.dp(284) : 284
        clip: true
        focus: true
        activeFocusOnTab: true
        ScrollBar.vertical: ScrollBar {
            id: verticalScrollBar
            policy: ScrollBar.AsNeeded
        }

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
        visible: root.state && root.state.titleSortActive && root.visibleQuickIndex.length > 1
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: root.scrollTrackTop
        height: root.scrollTrackHeight
        width: root.helpers ? root.helpers.dp(22) : 22
        spacing: 3
        clip: true

        Repeater {
            model: root.visibleQuickIndex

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
