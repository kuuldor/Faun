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
    signal playRequested(var item, var key)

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
        if (isFolderView() || isPlaylistView())
            folderList.scrollByPage(direction)
        else
            libraryGrid.scrollByPage(direction)
    }

    function scrollToIndex(label) {
        if (!state)
            return

        if (isFolderView() || isPlaylistView()) {
            var listModel = isPlaylistView() ? (state ? state.contents || [] : []) : (state ? state.folderContentsWithParent() : [])
            for (var f = 0; f < listModel.length; f++) {
                if (state.itemFirstChar(listModel[f]) === label) {
                    folderList.positionViewAtIndex(f, ListView.Beginning)
                    return
                }
            }
            return
        }

        var columns = Math.max(1, Math.floor(libraryGrid.width / libraryGrid.cellWidth))
        for (var i = 0; i < state.contents.length; i++) {
            if (state.itemFirstChar(state.contents[i]) === label) {
                var rowIndex = Math.floor(i / columns) * columns
                libraryGrid.positionViewAtIndex(rowIndex, GridView.Beginning)
                return
            }
        }
    }

    function isFolderView() {
        if (!state)
            return false
        var type = state.displayType()
        return type && (type.key === "folder" || type.type === "folder")
    }

    function isPlaylistView() {
        return state ? state.isPlaylistView() : false
    }

    function folderTitle(item) {
        if (item.__folderParent)
            return "Parent Folder"
        return item.title || item.tag || item.key || "Folder"
    }

    function isFolderItem(item) {
        if (!item)
            return false
        if (item.__folderParent)
            return true
        var ratingKey = (item.rating_key || item.ratingKey || "").toString()
        if (item.item_kind === "playable" || (ratingKey.length > 0 && ratingKey !== "0"))
            return false
        var type = (item.media_type || item.type || item.item_subtype || "").toString().toLowerCase()
        if (type === "movie" || type === "episode" || type === "track" || type === "clip")
            return false
        return !!item.key
    }

    function itemTitle(item) {
        if (item.__folderParent)
            return "Parent Folder"
        return item.title || item.tag || item.key || ""
    }

    function itemMeta(item) {
        if (isFolderItem(item))
            return folderMeta(item)
        if (root.isPlaylistView()) {
            var parts = []
            if (item.leafCount !== undefined && item.leafCount > 0)
                parts.push(item.leafCount + " tracks")
            if (item.duration_ms && root.helpers)
                parts.push(root.helpers.formatDuration(item.duration_ms))
            return parts.join(" • ")
        }
        if (root.helpers) {
            var episode = root.helpers.formatEpisodeInfo(item)
            if (episode)
                return episode
        }
        var parts = []
        if (item.year)
            parts.push(item.year)
        if (item.duration_ms && root.helpers)
            parts.push(root.helpers.formatDuration(item.duration_ms))
        if (item.media_type)
            parts.push(item.media_type)
        return parts.join(" • ")
    }

    function rowSummary(item) {
        if (isFolderItem(item))
            return ""
        return item.summary || ""
    }

    function hasThumb(item) {
        if (!root.helpers || !item)
            return false
        return root.helpers.posterUrl(item).length > 0
    }

    function isPlaylistRow(item) {
        if (!item || isFolderItem(item))
            return false
        return isPlaylistView()
    }

    function folderMeta(item) {
        if (item.__folderParent)
            return ""
        var parts = []
        if (item.leafCount !== undefined)
            parts.push(item.leafCount + " items")
        else if (item.size !== undefined)
            parts.push(item.size + " items")
        return parts.join(" • ")
    }

    function paintFolderIcon(ctx, width, height, color) {
        ctx.reset()
        ctx.clearRect(0, 0, width, height)
        ctx.strokeStyle = color
        ctx.lineWidth = Math.max(1.8, root.helpers ? root.helpers.dp(1.8) : 1.8)
        ctx.lineCap = "round"
        ctx.lineJoin = "round"
        ctx.beginPath()
        ctx.moveTo(width * 0.16, height * 0.34)
        ctx.lineTo(width * 0.38, height * 0.34)
        ctx.lineTo(width * 0.46, height * 0.44)
        ctx.lineTo(width * 0.84, height * 0.44)
        ctx.lineTo(width * 0.84, height * 0.76)
        ctx.lineTo(width * 0.16, height * 0.76)
        ctx.closePath()
        ctx.stroke()
    }

    function paintParentFolderIcon(ctx, width, height, color) {
        ctx.reset()
        ctx.clearRect(0, 0, width, height)
        ctx.strokeStyle = color
        ctx.fillStyle = color
        ctx.lineWidth = Math.max(3.2, root.helpers ? root.helpers.dp(3.2) : 3.2)
        ctx.lineCap = "round"
        ctx.lineJoin = "round"

        var cornerX = width * 0.28
        var cornerY = height * 0.66
        var rightX = width * 0.82
        var topY = height * 0.16

        ctx.beginPath()
        ctx.moveTo(cornerX, cornerY)
        ctx.lineTo(rightX, cornerY)
        ctx.stroke()

        ctx.beginPath()
        ctx.moveTo(cornerX, topY)
        ctx.lineTo(cornerX, cornerY)
        ctx.stroke()

        var a = width * 0.2
        ctx.beginPath()
        ctx.moveTo(cornerX, topY - a * 0.1)
        ctx.lineTo(cornerX - a, topY + a)
        ctx.lineTo(cornerX + a, topY + a)
        ctx.closePath()
        ctx.fill()
    }

    function paintPlaylistIcon(ctx, width, height, color) {
        ctx.reset()
        ctx.clearRect(0, 0, width, height)
        ctx.strokeStyle = color
        ctx.fillStyle = color
        ctx.lineCap = "round"
        ctx.lineJoin = "round"

        ctx.lineWidth = Math.max(2.2, root.helpers ? root.helpers.dp(2.2) : 2.2)

        ctx.beginPath()
        ctx.moveTo(width * 0.1, height * 0.22)
        ctx.lineTo(width * 0.42, height * 0.22)
        ctx.stroke()

        ctx.beginPath()
        ctx.moveTo(width * 0.1, height * 0.44)
        ctx.lineTo(width * 0.42, height * 0.44)
        ctx.stroke()

        ctx.beginPath()
        ctx.moveTo(width * 0.1, height * 0.66)
        ctx.lineTo(width * 0.28, height * 0.66)
        ctx.stroke()

        ctx.lineWidth = Math.max(1.8, root.helpers ? root.helpers.dp(1.8) : 1.8)

        ctx.beginPath()
        ctx.moveTo(width * 0.66, height * 0.13)
        ctx.lineTo(width * 0.66, height * 0.67)
        ctx.moveTo(width * 0.66, height * 0.13)
        ctx.quadraticCurveTo(width * 0.78, height * 0.14, width * 0.9, height * 0.22)
        ctx.stroke()

        ctx.beginPath()
        ctx.ellipse(width * 0.48, height * 0.66, width * 0.18, height * 0.13, -0.25, 0, Math.PI * 2)
        ctx.fill()

        ctx.beginPath()
        ctx.moveTo(width * 0.63, height * 0.64)
        ctx.lineTo(width * 0.66, height * 0.67)
        ctx.stroke()
    }

    function activateFolderListItem(item) {
        if (item.__folderParent) {
            root.state.navigateFolderUp()
        } else if (isFolderItem(item)) {
            root.state.selectCategory(item)
        } else {
            root.itemActivated(item, item.rating_key || item.ratingKey || "")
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
        visible: !root.isFolderView() && !root.isPlaylistView()
        model: root.state.contents || []
        cellWidth: root.helpers ? root.helpers.dp(168) : 168
        cellHeight: root.helpers ? root.helpers.dp(root.state && root.state.sortExtraVisible() ? 302 : 284)
            : (root.state && root.state.sortExtraVisible() ? 302 : 284)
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
            extraInfo: root.state ? root.state.sortExtraValue(modelData) : ""
            onActivated: function(key) { root.itemActivated(modelData, key) }
            onPlayRequested: function(key) { root.playRequested(modelData, key) }
        }
    }

    ListView {
        id: folderList
        anchors.fill: parent
        visible: root.isFolderView() || root.isPlaylistView()
        model: root.isPlaylistView() ? (root.state ? root.state.contents || [] : []) : (root.state ? root.state.folderContentsWithParent() : [])
        spacing: root.helpers ? root.helpers.dp(6) : 6
        clip: true
        focus: true
        activeFocusOnTab: true
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        function scrollByPage(direction) {
            var maxY = Math.max(0, contentHeight - height)
            contentY = Math.max(0, Math.min(maxY, contentY + direction * height * 0.85))
        }

        delegate: Rectangle {
            width: folderList.width
            height: root.isFolderItem(modelData) ? (root.helpers ? root.helpers.dp(82) : 82) : (root.isPlaylistRow(modelData) ? (root.helpers ? root.helpers.dp(82) : 82) : (root.helpers ? root.helpers.dp(118) : 118))
            radius: root.helpers ? root.helpers.dp(10) : 10
            color: folderHover.hovered ? "#1a2430" : "transparent"

            HoverHandler { id: folderHover }

            Row {
                anchors.fill: parent
                anchors.margins: root.helpers ? root.helpers.dp(10) : 10
                spacing: root.helpers ? root.helpers.dp(14) : 14

                Rectangle {
                    width: root.isFolderItem(modelData) ? (root.helpers ? root.helpers.dp(62) : 62) : (root.isPlaylistRow(modelData) ? (root.helpers ? root.helpers.dp(62) : 62) : (root.helpers ? root.helpers.dp(132) : 132))
                    height: root.isFolderItem(modelData) ? (root.helpers ? root.helpers.dp(62) : 62) : (root.isPlaylistRow(modelData) ? (root.helpers ? root.helpers.dp(62) : 62) : (root.helpers ? root.helpers.dp(78) : 78))
                    radius: root.helpers ? root.helpers.dp(8) : 8
                    color: "#111923"
                    border.color: "#273244"
                    border.width: 1
                    anchors.verticalCenter: parent.verticalCenter
                    clip: true

                    Canvas {
                        id: folderIcon
                        visible: root.isFolderItem(modelData)
                        anchors.centerIn: parent
                        width: root.helpers ? root.helpers.dp(34) : 34
                        height: root.helpers ? root.helpers.dp(34) : 34
                        onPaint: {
                            if (modelData.__folderParent)
                                root.paintParentFolderIcon(getContext("2d"), width, height, "#8b9bb5")
                            else
                                root.paintFolderIcon(getContext("2d"), width, height, "#8b9bb5")
                        }
                    }

                    Canvas {
                        id: playlistIcon
                        visible: root.isPlaylistRow(modelData) && !root.hasThumb(modelData)
                        anchors.centerIn: parent
                        width: root.helpers ? root.helpers.dp(38) : 38
                        height: root.helpers ? root.helpers.dp(38) : 38
                        onPaint: root.paintPlaylistIcon(getContext("2d"), width, height, "#8b9bb5")
                    }

                    Image {
                        visible: !root.isFolderItem(modelData) && (!root.isPlaylistRow(modelData) || root.hasThumb(modelData))
                        anchors.fill: parent
                        source: root.helpers ? root.helpers.posterUrl(modelData) : ""
                        fillMode: Image.PreserveAspectCrop
                    }
                }

                Column {
                    width: parent.width
                        - (root.helpers ? root.helpers.dp(86) : 86)
                        - (root.isFolderItem(modelData) || root.isPlaylistRow(modelData) ? 0 : (root.helpers ? root.helpers.dp(132) : 132))
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: root.helpers ? root.helpers.dp(5) : 5

                    Text {
                        width: parent.width
                        text: root.itemTitle(modelData)
                        color: "#dbe3ed"
                        font.pixelSize: root.helpers ? root.helpers.sp(16) : 16
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                        maximumLineCount: 1
                    }

                    Text {
                        width: parent.width
                        text: root.itemMeta(modelData)
                        color: "#7f90a6"
                        font.pixelSize: root.helpers ? root.helpers.sp(12) : 12
                        visible: text.length > 0
                        elide: Text.ElideRight
                        maximumLineCount: 1
                    }

                    Text {
                        width: parent.width
                        text: root.rowSummary(modelData)
                        color: "#95a3b7"
                        font.pixelSize: root.helpers ? root.helpers.sp(13) : 13
                        visible: text.length > 0
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }
                }
            }

            Item {
                x: root.helpers ? root.helpers.dp(23) : 23
                y: (parent.height - (root.helpers ? root.helpers.dp(36) : 36)) / 2
                width: root.helpers ? root.helpers.dp(36) : 36
                height: root.helpers ? root.helpers.dp(36) : 36
                z: 2
                visible: root.isPlaylistRow(modelData) || (root.isFolderItem(modelData) && !modelData.__folderParent)
                opacity: folderHover.hovered ? 1.0 : 0.0
                Behavior on opacity { NumberAnimation { duration: 150 } }

                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: thumbPlayHover.hovered ? "#f1b66a" : "transparent"
                    border.color: "#f5f6f8"
                    border.width: root.helpers ? root.helpers.dp(2) : 2
                }

                Canvas {
                    id: thumbPlayTriangle
                    anchors.centerIn: parent
                    width: root.helpers ? root.helpers.dp(13) : 13
                    height: root.helpers ? root.helpers.dp(15) : 15
                    onPaint: {
                        var c = getContext("2d")
                        c.clearRect(0, 0, width, height)
                        c.fillStyle = thumbPlayHover.hovered ? "#0b0f14" : "#f5f6f8"
                        c.beginPath()
                        c.moveTo(width * 0.22, height * 0.12)
                        c.lineTo(width * 0.22, height * 0.88)
                        c.lineTo(width * 0.88, height * 0.5)
                        c.closePath()
                        c.fill()
                    }
                    Connections {
                        target: thumbPlayHover
                        function onHoveredChanged() { thumbPlayTriangle.requestPaint() }
                    }
                }

                HoverHandler { id: thumbPlayHover; cursorShape: Qt.PointingHandCursor }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: function(mouse) {
                        mouse.accepted = true
                        var key = (modelData.rating_key || modelData.ratingKey || "").toString()
                        if ((!key || key === "0") && modelData.key) {
                            var match = modelData.key.toString().match(/\/library\/metadata\/([0-9]+)/)
                            if (match && match.length > 1)
                                key = match[1]
                            else if (root.isFolderItem(modelData) && !modelData.__folderParent)
                                key = modelData.key
                        }
                        if (key && (key !== "0" || (root.isFolderItem(modelData) && !modelData.__folderParent)))
                            root.playRequested(modelData, key)
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                z: 1
                onClicked: root.activateFolderListItem(modelData)
            }
        }
    }

    Column {
        id: quickIndexColumn
        visible: !root.isFolderView() && !root.isPlaylistView() && root.state && root.state.titleSortActive && root.visibleQuickIndex.length > 1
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
