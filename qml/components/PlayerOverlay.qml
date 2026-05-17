import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import com.faun.app 1.0
import com.faun.native 1.0

Rectangle {
    id: playerRoot
    anchors.fill: parent
    color: minimized ? "transparent" : "#000000"
    visible: false

    property string title: ""
    property string posterUrl: ""
    property var appState
    property var helpers
    property bool minimized: false
    property bool queueDrawerOpen: false
    property bool settingsDrawerOpen: false
    property bool fullscreen: false
    property bool fullscreenEnteredByPlayer: false
    property int previousWindowVisibility: Window.Windowed
    property int repeatMode: 0
    property bool shuffleMode: false
    property var shuffleOrder: []
    property int shuffleIndex: 0
    property real seekValue: 0
    property real pendingSeekAfterSourceMs: 0
    readonly property int bottomBarHeight: 104
    readonly property int minimizedPreviewMargin: 14
    readonly property int minimizedPreviewHeight: bottomBarHeight - minimizedPreviewMargin * 2
    readonly property int minimizedPreviewWidth: Math.round(minimizedPreviewHeight * 16 / 9)
    property var queueItems: {
        if (!appState) return []
        try { return JSON.parse(appState.playQueueJson) } catch (e) { return [] }
    }
    property var audioTracks: {
        try { return JSON.parse(video.audioTracksJson) } catch (e) { return [] }
    }
    property var subtitleTracks: {
        try { return JSON.parse(video.subtitleTracksJson) } catch (e) { return [] }
    }
    property var chapters: {
        try { return JSON.parse(video.chaptersJson) } catch (e) { return [] }
    }
    property var audioTrackOptions: {
        var options = []
        for (var i = 0; i < audioTracks.length; i++)
            options.push({ label: trackLabel(audioTracks[i], "Audio " + (i + 1)), value: audioTracks[i].id })
        return options.length > 0 ? options : [{ label: "Unavailable", value: "" }]
    }
    property var subtitleTrackOptions: {
        var options = [{ label: "Off", value: "no" }]
        for (var i = 0; i < subtitleTracks.length; i++)
            options.push({ label: trackLabel(subtitleTracks[i], "Subtitle " + (i + 1)), value: subtitleTracks[i].id })
        return options
    }
    property var chapterOptions: {
        var options = []
        for (var i = 0; i < chapters.length; i++)
            options.push({ label: chapterLabel(chapters[i]), value: chapters[i].index })
        return options.length > 0 ? options : [{ label: "No chapters", value: -1 }]
    }
    
    property var qualityOptions: {
        if (!appState) return [{ label: "Original", id: "original" }]
        try {
            var options = JSON.parse(appState.playbackQualityOptionsJson)
            return options.length > 0 ? options : [{ label: "Original", id: "original" }]
        } catch (e) {
            return [{ label: "Original", id: "original" }]
        }
    }
    readonly property var speedOptions: [
        { label: "0.50x", value: 0.5 },
        { label: "0.75x", value: 0.75 },
        { label: "Normal", value: 1.0 },
        { label: "1.25x", value: 1.25 },
        { label: "1.50x", value: 1.5 },
        { label: "1.75x", value: 1.75 },
        { label: "2.00x", value: 2.0 }
    ]

    signal closed

    component PlayerControlIcon: Canvas {
        id: iconCanvas
        width: 20
        height: 20
        property string icon: ""
        property string iconColor: "#c5c7cc"
        property string iconText: ""

        onIconChanged: requestPaint()
        onIconColorChanged: requestPaint()
        onIconTextChanged: requestPaint()

        function triangle(ctx, ax, ay, bx, by, cx, cy) {
            ctx.beginPath()
            ctx.moveTo(ax, ay)
            ctx.lineTo(bx, by)
            ctx.lineTo(cx, cy)
            ctx.closePath()
            ctx.fill()
        }

        function line(ctx, ax, ay, bx, by) {
            ctx.beginPath()
            ctx.moveTo(ax, ay)
            ctx.lineTo(bx, by)
            ctx.stroke()
        }

        onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            ctx.fillStyle = iconColor
            ctx.strokeStyle = iconColor
            ctx.lineWidth = 2
            ctx.lineCap = "round"
            ctx.lineJoin = "round"

            if (icon === "down") {
                line(ctx, 5, 8, 10, 13)
                line(ctx, 10, 13, 15, 8)
            } else if (icon === "fullscreen") {
                line(ctx, 4, 8, 4, 4); line(ctx, 4, 4, 8, 4)
                line(ctx, 16, 8, 16, 4); line(ctx, 16, 4, 12, 4)
                line(ctx, 4, 12, 4, 16); line(ctx, 4, 16, 8, 16)
                line(ctx, 16, 12, 16, 16); line(ctx, 16, 16, 12, 16)
            } else if (icon === "restore") {
                ctx.strokeRect(4, 8, 8, 8)
                ctx.strokeRect(8, 4, 8, 8)
            } else if (icon === "previous") {
                ctx.fillRect(2, 4, 3, 12)
                triangle(ctx, 17, 4, 7, 10, 17, 16)
            } else if (icon === "next") {
                triangle(ctx, 3, 4, 13, 10, 3, 16)
                ctx.fillRect(15, 4, 3, 12)
            } else if (icon === "play") {
                triangle(ctx, 7, 4, 17, 11, 7, 18)
            } else if (icon === "pause") {
                ctx.fillRect(5, 4, 4, 14)
                ctx.fillRect(13, 4, 4, 14)
            } else if (icon === "stop") {
                ctx.fillRect(4, 4, 12, 12)
            } else if (icon === "replay10" || icon === "forward30") {
                var back = icon === "replay10"
                ctx.lineWidth = 2

                if (back) {
                    line(ctx, 13, 20, 22, 20)
                    line(ctx, 22, 20, 22, 7)
                    line(ctx, 22, 7, 3, 7)
                    triangle(ctx, 3, 7, 8, 3.8, 8, 10.2)
                } else {
                    line(ctx, 11, 20, 2, 20)
                    line(ctx, 2, 20, 2, 7)
                    line(ctx, 2, 7, 21, 7)
                    triangle(ctx, 21, 7, 16, 3.8, 16, 10.2)
                }

                ctx.font = "bold 8px sans-serif"
                ctx.textAlign = "center"
                ctx.textBaseline = "middle"
                ctx.fillText(back ? "10" : "30", back ? 5 : 19, 19)
            } else if (icon === "more") {
                ctx.beginPath(); ctx.arc(10, 5, 1.4, 0, Math.PI * 2); ctx.fill()
                ctx.beginPath(); ctx.arc(10, 10, 1.4, 0, Math.PI * 2); ctx.fill()
                ctx.beginPath(); ctx.arc(10, 15, 1.4, 0, Math.PI * 2); ctx.fill()
            } else if (icon === "repeat") {
                line(ctx, 4, 6, 13, 6); line(ctx, 13, 6, 10, 3); line(ctx, 13, 6, 10, 9)
                line(ctx, 15, 13, 6, 13); line(ctx, 6, 13, 9, 10); line(ctx, 6, 13, 9, 16)
            } else if (icon === "shuffle") {
                line(ctx, 4, 6, 8, 6); line(ctx, 8, 6, 13, 14); line(ctx, 13, 14, 17, 14)
                line(ctx, 4, 14, 8, 14); line(ctx, 8, 14, 13, 6); line(ctx, 13, 6, 17, 6)
                line(ctx, 15, 4, 17, 6); line(ctx, 15, 8, 17, 6)
                line(ctx, 15, 12, 17, 14); line(ctx, 15, 16, 17, 14)
            } else if (icon === "sliders") {
                line(ctx, 4, 6, 16, 6); line(ctx, 4, 14, 16, 14)
                ctx.beginPath(); ctx.arc(8, 6, 2, 0, Math.PI * 2); ctx.fill()
                ctx.beginPath(); ctx.arc(13, 14, 2, 0, Math.PI * 2); ctx.fill()
            } else if (icon === "playlist") {
                line(ctx, 5, 5, 16, 5); line(ctx, 5, 10, 16, 10); line(ctx, 5, 15, 13, 15)
                triangle(ctx, 15, 13, 18, 15, 15, 17)
            } else if (icon === "queue") {
                line(ctx, 5, 5, 16, 5); line(ctx, 5, 10, 16, 10); line(ctx, 5, 15, 16, 15)
                ctx.fillRect(2, 4, 1.5, 1.5); ctx.fillRect(2, 9, 1.5, 1.5); ctx.fillRect(2, 14, 1.5, 1.5)
            } else if (icon === "volume") {
                ctx.beginPath()
                ctx.moveTo(3, 8); ctx.lineTo(7, 8); ctx.lineTo(12, 4); ctx.lineTo(12, 16); ctx.lineTo(7, 12); ctx.lineTo(3, 12)
                ctx.closePath(); ctx.fill()
                ctx.beginPath(); ctx.arc(12, 10, 4, -0.65, 0.65); ctx.stroke()
                ctx.beginPath(); ctx.arc(12, 10, 7, -0.55, 0.55); ctx.stroke()
            } else if (icon === "muted") {
                ctx.beginPath()
                ctx.moveTo(3, 8); ctx.lineTo(7, 8); ctx.lineTo(12, 4); ctx.lineTo(12, 16); ctx.lineTo(7, 12); ctx.lineTo(3, 12)
                ctx.closePath(); ctx.fill()
                line(ctx, 15, 7, 19, 13); line(ctx, 19, 7, 15, 13)
            }

            if (iconText.length > 0) {
                ctx.beginPath()
                ctx.arc(16.5, 16.5, 4.2, 0, Math.PI * 2)
                ctx.fillStyle = "#14161b"
                ctx.fill()
                ctx.font = "bold 7px sans-serif"
                ctx.fillStyle = iconColor
                ctx.textAlign = "center"
                ctx.textBaseline = "middle"
                ctx.fillText(iconText, 16.5, 16.5)
            }
        }
    }

    function show() {
        playerRoot.visible = true
        playerRoot.forceActiveFocus()
        resetAutoHide()
    }

    function close() {
        restoreFullscreen()
        minimized = false
        playerRoot.visible = false
        queueDrawerOpen = false
        settingsDrawerOpen = false
        resetPlaybackModes()
        video.mpvStop()
        closed()
    }

    function resetAutoHide() {
        controlsContainer.opacity = 1.0
        if (minimized || settingsDrawerOpen) {
            autoHideTimer.stop()
            return
        }
        autoHideTimer.restart()
    }

    function minimizePlayback() {
        restoreFullscreen()
        queueDrawerOpen = false
        settingsDrawerOpen = false
        minimized = true
        resetAutoHide()
    }

    function restorePlaybackView() {
        minimized = false
        playerRoot.forceActiveFocus()
        resetAutoHide()
    }

    function toggleRepeat() {
        repeatMode = (repeatMode + 1) % 3
    }

    function toggleFullscreen() {
        var window = playerRoot.Window.window
        if (!window)
            return
        if (!fullscreen) {
            previousWindowVisibility = window.visibility
            fullscreenEnteredByPlayer = true
            fullscreen = true
            window.visibility = Window.FullScreen
        } else {
            window.visibility = previousWindowVisibility
            fullscreen = false
            fullscreenEnteredByPlayer = false
        }
    }

    function restoreFullscreen() {
        if (!fullscreenEnteredByPlayer)
            return
        var window = playerRoot.Window.window
        if (window)
            window.visibility = previousWindowVisibility
        fullscreen = false
        fullscreenEnteredByPlayer = false
    }

    function resetPlaybackModes() {
        repeatMode = 0
        shuffleMode = false
        resetShuffleState()
    }

    function resetShuffleState() {
        shuffleOrder = []
        shuffleIndex = 0
    }

    function hasShufflePrevious() {
        return shuffleMode && shuffleIndex > 0
    }

    function hasShuffleNext() {
        return shuffleMode && shuffleIndex + 1 < shuffleOrder.length
    }

    function toggleShuffle() {
        shuffleMode = !shuffleMode
        if (shuffleMode) {
            shuffleIndex = 0
            var arr = []
            for (var i = 0; i < queueItems.length; i++) arr.push(i)
            for (var j = arr.length - 1; j > 0; j--) {
                var k = Math.floor(Math.random() * (j + 1))
                var temp = arr[j]; arr[j] = arr[k]; arr[k] = temp
            }
            var cur = appState.playQueueIndex
            var curPos = arr.indexOf(cur)
            if (curPos >= 0) { arr.splice(curPos, 1); arr.unshift(cur) }
            shuffleOrder = arr
        } else {
            resetShuffleState()
        }
    }

    function shuffleNext() {
        if (shuffleIndex + 1 < shuffleOrder.length) {
            shuffleIndex++
            appState.playQueueAt(shuffleOrder[shuffleIndex])
        }
    }

    function shufflePrev() {
        if (shuffleIndex > 0) {
            shuffleIndex--
            appState.playQueueAt(shuffleOrder[shuffleIndex])
        }
    }

    Timer {
        id: autoHideTimer
        interval: 3000
        onTriggered: if (!settingsDrawerOpen) controlsContainer.opacity = 0.0
    }

    Timer {
        id: seekAfterSourceTimer
        interval: 700
        repeat: false
        onTriggered: {
            if (pendingSeekAfterSourceMs > 0) {
                video.mpvSeek(pendingSeekAfterSourceMs)
                pendingSeekAfterSourceMs = 0
            }
        }
    }

    Timer {
        id: timelineTimer
        interval: 10000
        repeat: true
        running: video.playing
        onTriggered: appState.reportTimeline("playing", video.position || 0, video.duration || 0)
        onRunningChanged: {
            if (!running && playerRoot.visible) appState.reportTimeline("stopped", video.position || 0, video.duration || 0)
        }
    }

    VideoSurface {
        id: video
        x: playerRoot.minimized ? playerRoot.minimizedPreviewMargin : 0
        y: playerRoot.minimized ? playerRoot.height - playerRoot.bottomBarHeight + playerRoot.minimizedPreviewMargin : 0
        width: playerRoot.minimized ? playerRoot.minimizedPreviewWidth : playerRoot.width
        height: playerRoot.minimized ? playerRoot.minimizedPreviewHeight : playerRoot.height
        z: playerRoot.minimized ? 3 : 0
        onPositionChanged: if (!seekSlider.pressed) playerRoot.seekValue = position || 0
        onPlaybackEnded: {
            if (repeatMode === 2) {
                video.mpvReplay()
            } else if (shuffleMode && hasShuffleNext()) {
                shuffleNext()
            } else if (!shuffleMode && appState.hasNextQueueItem) {
                appState.playQueueNext()
            } else if (repeatMode === 1 && queueItems.length > 0) {
                if (shuffleMode)
                    toggleShuffle()
                appState.playQueueAt(0)
            } else {
                close()
            }
        }

        MouseArea {
            id: minimizedPreviewMouse
            anchors.fill: parent
            enabled: playerRoot.minimized
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: playerRoot.restorePlaybackView()
        }
    }

    Rectangle {
        visible: playerRoot.minimized && minimizedPreviewMouse.containsMouse
        x: video.x + video.width / 2 - width / 2
        y: video.y + 8
        width: 34
        height: 26
        radius: 13
        color: "#b0000000"
        z: 4

        PlayerControlIcon {
            anchors.centerIn: parent
            icon: "down"
            iconColor: "#f0f2f5"
            rotation: 180
        }
    }

    Connections {
        target: appState
        function onPlayQueueJsonChanged() {
            shuffleMode = false
            resetShuffleState()
        }

        function onPlaybackStreamUrlChanged() {
            if (appState.playbackStreamUrl !== "") {
                video.source = appState.playbackStreamUrl
                show()
            }
        }
    }

    MouseArea {
        id: mouseMonitor
        anchors.fill: parent
        enabled: !playerRoot.minimized
        hoverEnabled: true
        onPositionChanged: resetAutoHide()
        onClicked: function(mouse) {
            if (queueDrawerOpen) {
                var drawerX = parent.width - queueDrawer.width
                if (mouse.x < drawerX) {
                    queueDrawerOpen = false
                    return
                }
            }
            if (settingsDrawerOpen) {
                if (mouse.y < settingsDrawer.y) {
                    settingsDrawerOpen = false
                    resetAutoHide()
                    return
                }
            }
            if (mouse.button === Qt.LeftButton) {
                if (video.playing) video.mpvPause(); else video.mpvPlay()
            }
            resetAutoHide()
        }
    }

    Item {
        id: controlsContainer
        anchors.fill: parent
        opacity: 1.0
        Behavior on opacity { NumberAnimation { duration: 300 } }

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            Rectangle {
                visible: !playerRoot.minimized
                Layout.fillWidth: true
                Layout.preferredHeight: 64
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#d0000000" }
                    GradientStop { position: 0.7; color: "#70000000" }
                    GradientStop { position: 1.0; color: "transparent" }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onPositionChanged: resetAutoHide()
                    onClicked: function(mouse) {
                        mouse.accepted = true
                        resetAutoHide()
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 22
                    anchors.rightMargin: 22

                    Rectangle {
                        width: 34; height: 34; radius: 17; color: topLeftHover.hovered ? "#302f33" : "transparent"
                        MouseArea {
                            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: playerRoot.minimizePlayback()
                        }
                        HoverHandler { id: topLeftHover }
                        PlayerControlIcon { anchors.centerIn: parent; icon: "down"; iconColor: "#b9bcc1" }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        width: 34; height: 34; radius: 17; color: topRightHover.hovered ? "#302f33" : "transparent"
                        HoverHandler { id: topRightHover }
                        MouseArea {
                            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: toggleFullscreen()
                        }
                        PlayerControlIcon { anchors.centerIn: parent; icon: fullscreen ? "restore" : "fullscreen"; iconColor: "#b9bcc1" }
                    }
                }
            }

            Item { Layout.fillHeight: true }

            Rectangle {
                id: bottomBar
                Layout.fillWidth: true
                Layout.preferredHeight: playerRoot.bottomBarHeight
                color: "#d01f2024"
                border.color: "#36373c"
                border.width: 1
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#b81b1c20" }
                    GradientStop { position: 1.0; color: "#e51b1c20" }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onPositionChanged: resetAutoHide()
                    onClicked: function(mouse) {
                        mouse.accepted = true
                        resetAutoHide()
                    }
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 18
                    anchors.rightMargin: 18
                    spacing: 4

                    Slider {
                        id: seekSlider
                        Layout.fillWidth: true
                        Layout.preferredHeight: 18
                        Layout.topMargin: 0
                        from: 0
                        to: video.duration || 1
                        value: pressed ? playerRoot.seekValue : video.position || 0
                        enabled: video.duration > 0
                        stepSize: 1000

                        background: Rectangle {
                            x: seekSlider.leftPadding
                            y: seekSlider.topPadding + seekSlider.availableHeight / 2 - height / 2
                            implicitWidth: 200; implicitHeight: 2
                            width: seekSlider.availableWidth; height: implicitHeight
                            radius: 1; color: "#404147"
                            Rectangle {
                                width: seekSlider.visualPosition * parent.width
                                height: parent.height; radius: 1; color: "#e5a00d"
                            }
                        }
                        handle: Rectangle {
                            x: seekSlider.leftPadding + seekSlider.visualPosition * (seekSlider.availableWidth - width)
                            y: seekSlider.topPadding + seekSlider.availableHeight / 2 - height / 2
                            implicitWidth: seekSlider.pressed ? 12 : 10
                            implicitHeight: implicitWidth
                            radius: width / 2
                            color: seekSlider.pressed ? "#f6b82f" : "#e5a00d"
                        }
                        onPressedChanged: {
                            if (pressed) {
                                playerRoot.seekValue = video.position || 0
                            } else {
                                video.mpvSeek(playerRoot.seekValue)
                                resetAutoHide()
                            }
                        }
                        onMoved: {
                            playerRoot.seekValue = value
                            resetAutoHide()
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        ColumnLayout {
                            anchors.left: parent.left
                            anchors.leftMargin: playerRoot.minimized ? playerRoot.minimizedPreviewWidth + playerRoot.minimizedPreviewMargin * 2 : 0
                            anchors.verticalCenter: parent.verticalCenter
                            width: playerRoot.minimized
                                ? Math.min(360, Math.max(180, parent.width * 0.24))
                                : Math.min(420, Math.max(260, parent.width * 0.26))
                            spacing: 4

                            Text {
                                text: title || ""
                                color: "#dddfe3"; font.pixelSize: 15; font.weight: Font.DemiBold
                                elide: Text.ElideRight; Layout.fillWidth: true; maximumLineCount: 1
                            }
                            Text {
                                text: videoInfo()
                                color: "#92949a"; font.pixelSize: 13; Layout.fillWidth: true
                            }
                            Text {
                                text: formatTime(video.position || 0) + " / " + formatTime(video.duration || 0)
                                color: "#a6a8ad"; font.pixelSize: 13
                            }
                        }

                        RowLayout {
                            id: centerControls
                            anchors.centerIn: parent
                            spacing: 7

                            Rectangle {
                                width: 36; height: 36; radius: 8; color: "transparent"
                                opacity: (shuffleMode ? hasShufflePrevious() : appState.hasPreviousQueueItem) ? 1.0 : 0.35
                                MouseArea {
                                    anchors.fill: parent
                                    enabled: shuffleMode ? hasShufflePrevious() : appState.hasPreviousQueueItem
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (shuffleMode) shufflePrev()
                                        else appState.playQueuePrevious()
                                        resetAutoHide()
                                    }
                                }
                                PlayerControlIcon { anchors.centerIn: parent; icon: "previous"; iconColor: "#f5f6f8" }
                            }
                            Rectangle {
                                width: 36; height: 36; radius: 8; color: "transparent"
                                MouseArea {
                                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: { video.mpvSkipBack(10000); resetAutoHide() }
                                }
                                PlayerControlIcon { anchors.centerIn: parent; width: 24; height: 24; icon: "replay10"; iconColor: "#c5c7cc" }
                            }
                            Rectangle {
                                width: 46; height: 46; radius: 23; color: "transparent"
                                MouseArea {
                                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (video.playing) video.mpvPause(); else video.mpvPlay()
                                        resetAutoHide()
                                    }
                                }
                                PlayerControlIcon {
                                    anchors.centerIn: parent
                                    width: 22
                                    height: 22
                                    icon: video.playing ? "pause" : "play"
                                    iconColor: "#f5f6f8"
                                }
                            }
                            Rectangle {
                                width: 36; height: 36; radius: 8; color: "transparent"
                                MouseArea {
                                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: { video.mpvSkipForward(30000); resetAutoHide() }
                                }
                                PlayerControlIcon { anchors.centerIn: parent; width: 24; height: 24; icon: "forward30"; iconColor: "#c5c7cc" }
                            }
                            Rectangle {
                                width: 36; height: 36; radius: 8; color: "transparent"
                                opacity: (shuffleMode ? hasShuffleNext() : appState.hasNextQueueItem) ? 1.0 : 0.35
                                MouseArea {
                                    anchors.fill: parent
                                    enabled: shuffleMode ? hasShuffleNext() : appState.hasNextQueueItem
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (shuffleMode) shuffleNext()
                                        else appState.playQueueNext()
                                        resetAutoHide()
                                    }
                                }
                                PlayerControlIcon { anchors.centerIn: parent; icon: "next"; iconColor: "#f5f6f8" }
                            }
                            Rectangle {
                                width: 36; height: 36; radius: 8; color: "transparent"
                                MouseArea {
                                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: close()
                                }
                                PlayerControlIcon { anchors.centerIn: parent; icon: "stop"; iconColor: "#c5c7cc" }
                            }
                        }

                        RowLayout {
                            id: rightControls
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6

                            Item {
                                width: 32; height: 32
                                opacity: 0.35

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 6
                                    color: "transparent"
                                    PlayerControlIcon { anchors.centerIn: parent; icon: "more"; iconColor: "#aeb1b7" }
                                }
                            }
                            Rectangle { width: 32; height: 32; radius: 6; color: "transparent"
                                MouseArea {
                                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: toggleRepeat()
                                }
                                PlayerControlIcon { anchors.centerIn: parent; icon: "repeat"; iconColor: repeatMode > 0 ? "#e5a00d" : "#aeb1b7"; iconText: repeatMode === 2 ? "1" : "" }
                            }
                            Rectangle { width: 32; height: 32; radius: 6; color: "transparent"
                                MouseArea {
                                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: toggleShuffle()
                                }
                                PlayerControlIcon { anchors.centerIn: parent; icon: "shuffle"; iconColor: shuffleMode ? "#e5a00d" : "#aeb1b7" }
                            }
                            Rectangle { width: 32; height: 32; radius: 6; color: "transparent"
                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        settingsDrawerOpen = !settingsDrawerOpen
                                        if (settingsDrawerOpen)
                                            queueDrawerOpen = false
                                        resetAutoHide()
                                    }
                                }
                                PlayerControlIcon { anchors.centerIn: parent; icon: "sliders"; iconColor: "#aeb1b7" }
                            }
                            Rectangle { width: 32; height: 32; radius: 6; color: "transparent"
                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        queueDrawerOpen = !queueDrawerOpen
                                        if (queueDrawerOpen)
                                            settingsDrawerOpen = false
                                        resetAutoHide()
                                    }
                                }
                                PlayerControlIcon { anchors.centerIn: parent; icon: "playlist"; iconColor: "#aeb1b7" }
                            }

                            Rectangle {
                                width: 32; height: 32; radius: 6; color: "transparent"
                                MouseArea {
                                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: { video.mpvSetVolume(video.volume > 0 ? 0 : 100); resetAutoHide() }
                                }
                                PlayerControlIcon { anchors.centerIn: parent; icon: video.volume > 0 ? "volume" : "muted"; iconColor: "#c5c7cc" }
                            }

                            Item {
                                id: volumeSlider
                                Layout.preferredWidth: 18
                                Layout.preferredHeight: 40
                                Layout.alignment: Qt.AlignVCenter

                                function setVolumeFromY(yPos) {
                                    var clampedY = Math.max(0, Math.min(track.height, yPos - track.y))
                                    var nextVolume = Math.round((1 - clampedY / track.height) * 100)
                                    video.mpvSetVolume(nextVolume)
                                    resetAutoHide()
                                }

                                Rectangle {
                                    id: track
                                    anchors.centerIn: parent
                                    width: 3
                                    height: 40
                                    radius: 1
                                    color: "#4a4b50"
                                    Rectangle {
                                        anchors.bottom: parent.bottom
                                        width: parent.width
                                        height: Math.max(0, Math.min(100, video.volume || 0)) / 100 * parent.height
                                        radius: 1; color: "#e5a00d"
                                    }
                                }

                                Rectangle {
                                    width: 9
                                    height: 9
                                    radius: 5
                                    x: track.x + track.width / 2 - width / 2
                                    y: track.y + (1 - Math.max(0, Math.min(100, video.volume || 0)) / 100) * track.height - height / 2
                                    color: volumeMouse.pressed ? "#f6b82f" : "#e5a00d"
                                }

                                MouseArea {
                                    id: volumeMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onPressed: volumeSlider.setVolumeFromY(mouse.y)
                                    onPositionChanged: if (pressed) volumeSlider.setVolumeFromY(mouse.y)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        id: loadingBadge
        visible: !playerRoot.minimized && (video.loading || video.errorText.length > 0)
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 84
        width: Math.min(parent.width - 40, statusText.implicitWidth + 32)
        height: 40
        radius: 8
        color: "#d0181a20"
        border.color: video.errorText.length > 0 ? "#8a3d45" : "#383b43"
        border.width: 1
        z: 3

        Text {
            id: statusText
            anchors.centerIn: parent
            width: parent.width - 24
            text: video.errorText.length > 0 ? video.errorText : "Loading..."
            color: video.errorText.length > 0 ? "#ffb4b4" : "#e6e8ee"
            font.pixelSize: 14
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignHCenter
        }
    }

    Rectangle {
        id: settingsDrawer
        anchors.left: parent.left
        anchors.right: parent.right
        y: parent.height - playerRoot.bottomBarHeight - height
        height: Math.min(280, Math.max(230, parent.height - playerRoot.bottomBarHeight - 24))
        color: "#d824272c"
        visible: playerRoot.settingsDrawerOpen
        z: 2

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onPositionChanged: resetAutoHide()
            onClicked: function(mouse) {
                mouse.accepted = true
                resetAutoHide()
            }
        }

        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: 22
            width: Math.min(parent.width - 48, 520)
            spacing: 14

            Text {
                width: parent.width
                text: "PLAYBACK SETTINGS"
                color: "#f0f2f5"
                font.pixelSize: 16
                font.weight: Font.DemiBold
                horizontalAlignment: Text.AlignHCenter
            }

            GridLayout {
                width: parent.width
                columns: 2
                columnSpacing: 16
                rowSpacing: 10

                Text {
                    text: "QUALITY"
                    color: "#969aa2"
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    horizontalAlignment: Text.AlignRight
                    Layout.preferredWidth: 190
                }
                ComboBox {
                    id: qualityCombo
                    Layout.preferredWidth: 260
                    Layout.preferredHeight: 30
                    model: qualityOptions
                    textRole: "label"
                    valueRole: "id"
                    currentIndex: optionIndex(qualityOptions, appState ? appState.playbackQuality : "original", 0)
                    onActivated: {
                        if (!appState || currentValue === appState.playbackQuality)
                            return
                        pendingSeekAfterSourceMs = video.position || 0
                        appState.setPlaybackQuality(currentValue)
                        resetAutoHide()
                    }
                    background: Rectangle { color: "transparent" }
                    contentItem: Text {
                        text: qualityCombo.displayText + " ▾"
                        color: "#e5a00d"
                        font.pixelSize: 13
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                    }
                }

                Text {
                    text: "AUDIO STREAM"
                    color: "#969aa2"
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    horizontalAlignment: Text.AlignRight
                    Layout.preferredWidth: 190
                }
                ComboBox {
                    id: audioCombo
                    Layout.preferredWidth: 260
                    Layout.preferredHeight: 30
                    model: audioTrackOptions
                    textRole: "label"
                    valueRole: "value"
                    enabled: audioTracks.length > 0
                    currentIndex: optionIndex(audioTrackOptions, video.currentAudioId, 0)
                    onActivated: {
                        if (currentValue !== "")
                            video.mpvSelectAudioTrack(currentValue)
                        resetAutoHide()
                    }
                    background: Rectangle { color: "transparent" }
                    contentItem: Text {
                        text: audioCombo.displayText
                        color: audioCombo.enabled ? "#e5a00d" : "#62666e"
                        font.pixelSize: 13
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                    }
                }

                Text {
                    text: "SUBTITLES"
                    color: "#969aa2"
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    horizontalAlignment: Text.AlignRight
                    Layout.preferredWidth: 190
                }
                ComboBox {
                    id: subtitleCombo
                    Layout.preferredWidth: 260
                    Layout.preferredHeight: 30
                    model: subtitleTrackOptions
                    textRole: "label"
                    valueRole: "value"
                    currentIndex: optionIndex(subtitleTrackOptions, video.currentSubtitleId, 0)
                    onActivated: {
                        video.mpvSelectSubtitleTrack(currentValue)
                        resetAutoHide()
                    }
                    background: Rectangle { color: "transparent" }
                    contentItem: Text {
                        text: subtitleCombo.displayText
                        color: "#e5a00d"
                        font.pixelSize: 13
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                    }
                }

                Text {
                    text: "CHAPTER"
                    color: "#969aa2"
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    horizontalAlignment: Text.AlignRight
                    Layout.preferredWidth: 190
                }
                ComboBox {
                    id: chapterCombo
                    Layout.preferredWidth: 260
                    Layout.preferredHeight: 30
                    model: chapterOptions
                    textRole: "label"
                    valueRole: "value"
                    enabled: chapters.length > 0
                    currentIndex: 0
                    onActivated: {
                        if (currentValue >= 0)
                            video.mpvSelectChapter(currentValue)
                        resetAutoHide()
                    }
                    background: Rectangle { color: "transparent" }
                    contentItem: Text {
                        text: chapterCombo.displayText
                        color: chapterCombo.enabled ? "#e5a00d" : "#62666e"
                        font.pixelSize: 13
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                    }
                }

                Text {
                    text: "PLAYBACK SPEED"
                    color: "#969aa2"
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    horizontalAlignment: Text.AlignRight
                    Layout.preferredWidth: 190
                }
                ComboBox {
                    id: speedCombo
                    Layout.preferredWidth: 260
                    Layout.preferredHeight: 30
                    model: speedOptions
                    textRole: "label"
                    valueRole: "value"
                    currentIndex: optionIndex(speedOptions, video.speed, 2)
                    onActivated: {
                        video.mpvSetSpeed(currentValue)
                        resetAutoHide()
                    }
                    background: Rectangle { color: "transparent" }
                    contentItem: Text {
                        text: speedCombo.displayText
                        color: "#e5a00d"
                        font.pixelSize: 13
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }

    Rectangle {
        id: queueDrawer
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        width: Math.min(420, Math.max(320, parent.width * 0.28))
        color: "#e81b1c20"
        border.color: "#34363c"
        border.width: 1
        visible: playerRoot.queueDrawerOpen
        z: 2

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onPositionChanged: resetAutoHide()
            onClicked: function(mouse) {
                mouse.accepted = true
                resetAutoHide()
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 14

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "Play Queue"
                    color: "#f0f2f5"
                    font.pixelSize: 20
                    font.weight: Font.DemiBold
                }
                Text {
                    text: queueItems.length + " items"
                    color: "#8e929a"
                    font.pixelSize: 13
                    Layout.alignment: Qt.AlignBottom
                }
                Item { Layout.fillWidth: true }
                Rectangle {
                    width: 32
                    height: 32
                    radius: 16
                    color: closeQueueHover.hovered ? "#303137" : "transparent"
                    HoverHandler { id: closeQueueHover }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            queueDrawerOpen = false
                            resetAutoHide()
                        }
                    }
                    PlayerControlIcon { anchors.centerIn: parent; icon: "down"; iconColor: "#c6c8cd"; rotation: -90 }
                }
            }

            Flickable {
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: queueItems.length > 0
                contentWidth: width
                contentHeight: queueColumn.implicitHeight
                clip: true
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                Column {
                    id: queueColumn
                    width: parent.width
                    spacing: 8

                    Repeater {
                        model: queueItems
                        delegate: Rectangle {
                            width: queueColumn.width
                            height: 72
                            radius: 8
                            color: index === appState.playQueueIndex ? "#2a2c32" : (queueItemHover.hovered ? "#24262c" : "transparent")
                            border.color: index === appState.playQueueIndex ? "#4a4e57" : "transparent"
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 10

                                Rectangle {
                                    Layout.preferredWidth: 78
                                    Layout.preferredHeight: 46
                                    radius: 5
                                    color: "#111318"
                                    clip: true
                                    Image {
                                        anchors.fill: parent
                                        source: modelData && helpers ? helpers.posterUrl(modelData) : ""
                                        fillMode: Image.PreserveAspectCrop
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 3
                                    Text {
                                        text: modelData.title || ""
                                        color: index === appState.playQueueIndex ? "#f2f4f7" : "#cdd1d8"
                                        font.pixelSize: 14
                                        font.weight: index === appState.playQueueIndex ? Font.DemiBold : Font.Normal
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                        Layout.fillWidth: true
                                    }
                                    Text {
                                        text: {
                                            if (!helpers) return ""
                                            var parts = []
                                            var ep = helpers.formatEpisodeInfo(modelData)
                                            if (ep) parts.push(ep)
                                            var dur = helpers.formatDuration(modelData.duration_ms)
                                            if (dur) parts.push(dur)
                                            return parts.join("  \u2022  ")
                                        }
                                        color: "#8e929a"
                                        font.pixelSize: 12
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                }
                            }

                            HoverHandler { id: queueItemHover }
                             MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    appState.playQueueAt(index)
                                    queueDrawerOpen = false
                                    resetAutoHide()
                                }
                            }
                        }
                    }
                }
            }

            Text {
                visible: queueItems.length === 0
                Layout.fillWidth: true
                Layout.fillHeight: true
                text: "Queue is empty"
                color: "#8e929a"
                font.pixelSize: 14
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }
    }

    function videoInfo() {
        try {
            var item = JSON.parse(appState.playbackItemJson)
            var parts = []
            var subtype = (item.item_subtype || item.media_type || "").toString().toLowerCase()

            if (queueItems.length > 1) {
                var idx = appState.playQueueIndex + 1
                parts.push(idx + " / " + queueItems.length)
            }

            if (subtype === "track") {
                var artist = item.grandparent_title || item.grandparentTitle || ""
                var album = item.parent_title || item.parentTitle || ""
                if (artist) parts.push(artist)
                if (album) parts.push(album)
            } else if (subtype !== "photo") {
                if (subtype === "episode" && item.season_number && item.episode_number)
                    parts.push("S" + item.season_number + " E" + item.episode_number)
                var artist = item.grandparent_title || item.grandparentTitle || ""
                var album = item.parent_title || item.parentTitle || ""
                if (artist) parts.push(artist)
                if (album) parts.push(album)
            }
            if (item.year) parts.push(item.year + "")
            return parts.join("  \u2022  ")
        } catch (e) { return "" }
    }

    function formatTime(ms) {
        var totalSec = Math.floor(ms / 1000)
        var h = Math.floor(totalSec / 3600)
        var m = Math.floor((totalSec % 3600) / 60)
        var s = totalSec % 60
        var mm = m < 10 ? "0" + m : "" + m
        var ss = s < 10 ? "0" + s : "" + s
        if (h > 0) {
            var hh = h < 10 ? "0" + h : "" + h
            return hh + ":" + mm + ":" + ss
        }
        return mm + ":" + ss
    }

    function trackLabel(track, fallback) {
        var parts = []
        if (track.title) parts.push(track.title)
        if (track.lang) parts.push(track.lang)
        if (track.codec) parts.push(track.codec)
        if (track.forced) parts.push("Forced")
        if (track.external) parts.push("External")
        return parts.length > 0 ? parts.join("  \u2022  ") : fallback
    }

    function chapterLabel(chapter) {
        var title = chapter.title || ("Chapter " + ((chapter.index || 0) + 1))
        if (chapter.time === undefined)
            return title
        return formatTime(Math.round(chapter.time * 1000)) + "  \u2022  " + title
    }

    function optionIndex(options, value, fallback) {
        for (var i = 0; i < options.length; i++) {
            if (options[i].value === value)
                return i
            if (typeof options[i].value === "number" && Math.abs(options[i].value - value) < 0.01)
                return i
        }
        return fallback
    }

    Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Space || event.key === Qt.Key_MediaPlay) {
            event.accepted = true
            if (video.playing) video.mpvPause(); else video.mpvPlay()
        } else if (event.key === Qt.Key_Left) {
            event.accepted = true
            video.mpvSkipBack(10000)
        } else if (event.key === Qt.Key_Right) {
            event.accepted = true
            video.mpvSkipForward(30000)
        } else if (event.key === Qt.Key_Escape) {
            event.accepted = true
            close()
        }
        resetAutoHide()
    }
}
