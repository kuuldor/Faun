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
    property bool chapterDrawerOpen: false
    property bool fullscreen: false
    property bool fullscreenEnteredByPlayer: false
    property int previousWindowVisibility: Window.Windowed
    property int repeatMode: 0
    property bool shuffleMode: false
    property var shuffleOrder: []
    property int shuffleIndex: 0
    property real seekValue: 0
    property real pendingSeekAfterSourceMs: 0
    property string pendingInitialAudioPlexId: ""
    property string pendingInitialSubtitlePlexId: ""
    property string pendingInitialSourceUrl: ""
    property int playbackStallTicks: 0
    property int playbackStallNudgeCount: 0
    property real playbackStallLastPosition: -1
    property bool resumeDialogOpen: false
    property int draggingQueueIndex: -1
    property int queueDragTargetIndex: -1
    property int queueRemovingIndex: -1
    property int queuePendingRemoveIndex: -1
    property real queueDragStartX: 0
    property real queueDragStartY: 0
    property bool hideFullscreenCursor: fullscreen
        && visible
        && !minimized
        && video.playing
        && controlsContainer.opacity === 0.0
        && !queueDrawerOpen
        && !settingsDrawerOpen
        && !chapterDrawerOpen
        && !resumeDialogOpen
    readonly property int bottomBarHeight: 104
    readonly property int minimizedPreviewMargin: 14
    readonly property int minimizedPreviewHeight: bottomBarHeight - minimizedPreviewMargin * 2
    readonly property int minimizedPreviewWidth: Math.round(minimizedPreviewHeight * 16 / 9)
    property var queueItems: {
        if (!appState) return []
        try { return JSON.parse(appState.playQueueJson) } catch (e) { return [] }
    }
    property var playbackItem: {
        if (!appState) return ({})
        try { return JSON.parse(appState.playbackItemJson) } catch (e) { return ({}) }
    }
    property var playbackPartStreams: {
        var media = playbackItem.Media || []
        if (media.length === 0) return []
        var parts = media[0].Part || []
        if (parts.length === 0) return []
        return parts[0].Stream || []
    }
    property var audioTracks: {
        try { return JSON.parse(video.audioTracksJson) } catch (e) { return [] }
    }
    property var subtitleTracks: {
        try { return JSON.parse(video.subtitleTracksJson) } catch (e) { return [] }
    }
    property var chapters: {
        if (!appState) return []
        try {
            var plexChapters = JSON.parse(appState.playbackItemChaptersJson)
            if (plexChapters.length > 0) return plexChapters
        } catch (e) {}
        try { return JSON.parse(video.chaptersJson) } catch (e) { return [] }
    }
    property var audioTrackOptions: {
        var options = []
        var audioIndex = 0
        for (var i = 0; i < playbackPartStreams.length; i++) {
            var stream = playbackPartStreams[i]
            if (Number(stream.streamType) !== 2)
                continue
            audioIndex++
            options.push({
                label: trackLabel(stream, "Audio " + audioIndex),
                value: String(stream.id),
                mpvValue: mpvTrackIdForPlexStream(stream, "audio", audioIndex - 1)
            })
        }
        if (options.length > 0)
            return options
        for (var j = 0; j < audioTracks.length; j++)
            options.push({ label: trackLabel(audioTracks[j], "Audio " + (j + 1)), value: audioTracks[j].id, mpvValue: audioTracks[j].id })
        return options.length > 0 ? options : [{ label: "Unavailable", value: "" }]
    }
    property var subtitleTrackOptions: {
        var options = [{ label: "Off", value: "0", mpvValue: "no" }]
        var subtitleIndex = 0
        for (var i = 0; i < playbackPartStreams.length; i++) {
            var stream = playbackPartStreams[i]
            if (Number(stream.streamType) !== 3)
                continue
            subtitleIndex++
            options.push({
                label: trackLabel(stream, "Subtitle " + subtitleIndex),
                value: String(stream.id),
                mpvValue: mpvTrackIdForPlexStream(stream, "sub", subtitleIndex - 1)
            })
        }
        if (options.length > 1)
            return options
        for (var j = 0; j < subtitleTracks.length; j++)
            options.push({ label: trackLabel(subtitleTracks[j], "Subtitle " + (j + 1)), value: subtitleTracks[j].id, mpvValue: subtitleTracks[j].id })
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

    readonly property var subtitleColorOptions: [
        { label: "White", value: "#FFFFFF" },
        { label: "Yellow", value: "#FFFF00" },
        { label: "Cyan", value: "#00FFFF" },
        { label: "Green", value: "#00FF00" },
        { label: "Magenta", value: "#FF00FF" },
        { label: "Red", value: "#FF0000" }
    ]
    readonly property var subtitlePositionOptions: [
        { label: "Bottom", value: 100 },
        { label: "Mid-low", value: 75 },
        { label: "Middle", value: 50 },
        { label: "Mid-high", value: 25 },
        { label: "Top", value: 0 }
    ]
    readonly property var subtitleScaleOptions: [
        { label: "Tiny", value: 0.5 },
        { label: "Small", value: 0.75 },
        { label: "Normal", value: 1.0 },
        { label: "Large", value: 1.5 },
        { label: "Huge", value: 2.0 }
    ]

    signal closed

    function debugLog() {
        if (!appState || appState.logLevel !== "debug")
            return
        console.log.apply(console, arguments)
    }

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
            } else if (icon === "chapters") {
                var sw = 3.2, sh = 4, gapX = 4.8, gapY = 6
                for (var r = 0; r < 2; r++)
                    for (var c = 0; c < 3; c++)
                        ctx.fillRect(3.8 + c * gapX, 4.5 + r * gapY, sw, sh)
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

    component PlaybackComboBox: ComboBox {
        id: combo
        Layout.preferredWidth: 260
        Layout.preferredHeight: 30

        background: Rectangle { color: "transparent" }

        indicator: PlayerControlIcon {
            width: 16
            height: 16
            icon: "down"
            iconColor: combo.enabled ? "#e5a00d" : "#6f737b"
            visible: combo.count > 1
            x: combo.width - width - 4
            y: Math.round((combo.height - height) / 2)
        }

        contentItem: Item {
            Text {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.rightMargin: combo.count > 1 ? 24 : 0
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                text: combo.displayText
                color: combo.count > 1 ? "#e5a00d" : "#f5f6f8"
                font.pixelSize: 13
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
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
        chapterDrawerOpen = false
        resetPlaybackModes()
        appState.reportTimeline("stopped", video.position || 0, video.duration || 0)
        clearPendingInitialTrackSelection()
        video.mpvStop()
        closed()
    }

    function resetAutoHide() {
        controlsContainer.opacity = 1.0
        if (minimized || settingsDrawerOpen || chapterDrawerOpen) {
            autoHideTimer.stop()
            return
        }
        autoHideTimer.restart()
    }

    function queueIndexAtY(y) {
        var rowHeight = 72
        var spacing = 8
        return Math.max(0, Math.min(queueItems.length - 1, Math.floor(y / (rowHeight + spacing))))
    }

    function queueRowDisplacement(index) {
        var rowStep = 80
        if (queueRemovingIndex >= 0 && index > queueRemovingIndex)
            return -rowStep

        if (draggingQueueIndex < 0 || queueDragTargetIndex < 0 || index === draggingQueueIndex)
            return 0

        if (draggingQueueIndex < queueDragTargetIndex && index > draggingQueueIndex && index <= queueDragTargetIndex)
            return -rowStep
        if (draggingQueueIndex > queueDragTargetIndex && index >= queueDragTargetIndex && index < draggingQueueIndex)
            return rowStep
        return 0
    }

    Timer {
        id: queueRemoveAnimationTimer
        interval: 170
        repeat: false
        onTriggered: {
            var index = playerRoot.queuePendingRemoveIndex
            playerRoot.draggingQueueIndex = -1
            playerRoot.queueDragTargetIndex = -1
            playerRoot.queueRemovingIndex = -1
            playerRoot.queuePendingRemoveIndex = -1
            if (index >= 0)
                appState.removePlayQueueItem(index)
        }
    }

    function minimizePlayback() {
        restoreFullscreen()
        queueDrawerOpen = false
        settingsDrawerOpen = false
        chapterDrawerOpen = false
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
        interval: 3000
        repeat: true
        running: video.playing
        onTriggered: appState.reportTimeline("playing", video.position || 0, video.duration || 0)
        onRunningChanged: {
            if (!running && playerRoot.visible) appState.reportTimeline("paused", video.position || 0, video.duration || 0)
        }
    }

    Timer {
        id: playbackStallWatchdog
        interval: 1000
        repeat: true
        running: video.playing && !video.loading && video.errorText.length === 0 && video.duration > 0 && video.position < video.duration - 1000 && playerRoot.playbackStallNudgeCount < 1
        onTriggered: {
            var currentPosition = video.position || 0
            if (playbackStallLastPosition < 0 || Math.abs(currentPosition - playbackStallLastPosition) > 250) {
                playbackStallLastPosition = currentPosition
                playbackStallTicks = 0
                return
            }

            playbackStallTicks++
            if (playbackStallTicks < 4)
                return

            playbackStallNudgeCount++
            playbackStallTicks = 0
            playbackStallLastPosition = currentPosition
            debugLog("QML nudging stalled playback", "position", video.position, "duration", video.duration, "source", String(video.source || ""))
            video.mpvPause()
            playbackStallNudgeTimer.restart()
        }
    }

    Timer {
        id: playbackStallNudgeTimer
        interval: 120
        repeat: false
        onTriggered: {
            if (playerRoot.visible && video.source && video.errorText.length === 0)
                video.mpvPlay()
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
        onSourceChanged: {
            playerRoot.playbackStallTicks = 0
            playerRoot.playbackStallNudgeCount = 0
            playerRoot.playbackStallLastPosition = -1
            playbackStallNudgeTimer.stop()
        }
        onPlayingChanged: if (!playing) playbackStallTicks = 0
        onLoadingChanged: {
            if (loading) {
                appState.reportTimeline("buffering", position || 0, duration || 0)
            } else {
                if (playing) appState.reportTimeline("playing", position || 0, duration || 0)
                if (appState && appState.resumeOffsetMs > 0) {
                    video.mpvSeek(appState.resumeOffsetMs)
                    appState.clearResumeOffset()
                }
            }
        }
        onPlaybackEnded: {
            if (repeatMode === 2) {
                video.mpvReplay()
            } else if (shuffleMode && hasShuffleNext()) {
                appState.reportTimeline("stopped", video.position || 0, video.duration || 0, true)
                shuffleNext()
            } else if (!shuffleMode && appState.hasNextQueueItem) {
                appState.reportTimeline("stopped", video.position || 0, video.duration || 0, true)
                appState.playQueueNext()
            } else if (repeatMode === 1 && queueItems.length > 0) {
                appState.reportTimeline("stopped", video.position || 0, video.duration || 0, true)
                if (shuffleMode)
                    toggleShuffle()
                appState.playQueueAt(0)
            } else {
                appState.scrobble()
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
            if (appState.playbackStreamUrl === "") {
                clearPendingInitialTrackSelection()
                console.warn("QML_PLAYBACK_STREAM_URL_EMPTY clearing video source")
                video.source = ""
                return
            }
            console.warn("QML_PLAYBACK_STREAM_URL_WITH_TOKEN", appState.playbackStreamUrl)
            video.setPlexHeaders(appState.authToken)
            queueInitialTrackSelection()
            video.mpvSetInitialTracks(pendingInitialAudioMpvId(), pendingInitialSubtitleMpvId())
            clearPendingInitialTrackSelection()
            console.warn("QML_VIDEO_SOURCE_ASSIGN_WITH_TOKEN", appState.playbackStreamUrl)
            video.source = appState.playbackStreamUrl
            show()
        }

        function onPlaybackResumePendingChanged() {
            if (appState.playbackResumePending) {
                minimized = false
                show()
                playerRoot.resumeDialogOpen = true
            }
        }
    }

    MouseArea {
        id: mouseMonitor
        anchors.fill: parent
        enabled: !playerRoot.minimized
        hoverEnabled: true
        cursorShape: playerRoot.hideFullscreenCursor ? Qt.BlankCursor : Qt.ArrowCursor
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
            if (chapterDrawerOpen) {
                if (mouse.y < chapterDrawer.y) {
                    chapterDrawerOpen = false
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
        enabled: opacity > 0.01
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
                                        if (settingsDrawerOpen) {
                                            queueDrawerOpen = false
                                            chapterDrawerOpen = false
                                        }
                                        resetAutoHide()
                                    }
                                }
                                PlayerControlIcon { anchors.centerIn: parent; icon: "sliders"; iconColor: "#aeb1b7" }
                            }
                            Rectangle { width: 32; height: 32; radius: 6; color: "transparent"
                                visible: chapters.length > 0
                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        chapterDrawerOpen = !chapterDrawerOpen
                                        if (chapterDrawerOpen) {
                                            queueDrawerOpen = false
                                            settingsDrawerOpen = false
                                        }
                                        resetAutoHide()
                                    }
                                }
                                PlayerControlIcon { anchors.centerIn: parent; icon: "chapters"; iconColor: "#aeb1b7" }
                            }
                            Rectangle { width: 32; height: 32; radius: 6; color: "transparent"
                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        queueDrawerOpen = !queueDrawerOpen
                                        if (queueDrawerOpen) {
                                            settingsDrawerOpen = false
                                            chapterDrawerOpen = false
                                        }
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
        id: chapterDrawer
        anchors.left: parent.left
        anchors.right: parent.right
        y: parent.height - playerRoot.bottomBarHeight - height
        height: childrenRect.height
        color: "#d824272c"
        visible: playerRoot.chapterDrawerOpen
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
            anchors.topMargin: 14
            width: parent.width - 36
            spacing: 10

            Text {
                width: parent.width
                text: "CHAPTERS"
                color: "#f0f2f5"
                font.pixelSize: 16
                font.weight: Font.DemiBold
                horizontalAlignment: Text.AlignHCenter
            }

            ListView {
                id: chapterList
                width: parent.width
                height: Math.max(1, contentItem.childrenRect.height)
                orientation: ListView.Horizontal
                spacing: 12
                clip: true
                model: chapters

                delegate: Item {
                    width: 160
                    height: chapterCard.implicitHeight + 8

                    Rectangle {
                        id: chapterCard
                        anchors.fill: parent
                        anchors.margins: 4
                        implicitHeight: chapterColumn.implicitHeight + 16
                        radius: 8
                        color: chapterHover.hovered ? "#2a3545" : "#1a2430"
                        border.color: "#273244"
                        border.width: 1

                        Column {
                            id: chapterColumn
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 8

                            Rectangle {
                                id: chapterThumb
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: parent.width - 8
                                height: 70
                                radius: 6
                                color: "#0d1117"
                                border.color: "#202730"
                                border.width: 1
                                clip: true

                                Image {
                                    id: chapterThumbImage
                                    anchors.fill: parent
                                    source: chapterThumbUrl(modelData)
                                    fillMode: Image.PreserveAspectCrop
                                    visible: source.toString().length > 0
                                }

                                Text {
                                    anchors.centerIn: parent
                                    text: (modelData.index + 1).toString()
                                    color: "#4a6580"
                                    font.pixelSize: 28
                                    font.weight: Font.Bold
                                    visible: !chapterThumbImage.visible
                                }
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: parent.width - 8
                                text: modelData.title || ("Chapter " + (modelData.index + 1))
                                color: "#dbe3ed"
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                                maximumLineCount: 1
                                horizontalAlignment: Text.AlignHCenter
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: typeof modelData.time === "number" ? formatTime(modelData.time * 1000) : ""
                                color: "#7f90a6"
                                font.pixelSize: 11
                                visible: text.length > 0
                            }
                        }

                        HoverHandler { id: chapterHover; cursorShape: Qt.PointingHandCursor }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                selectChapter(modelData)
                                playerRoot.chapterDrawerOpen = false
                                resetAutoHide()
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
        height: childrenRect.height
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
            anchors.topMargin: 14
            width: Math.min(parent.width - 48, 520)
            spacing: 6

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
                columnSpacing: 12
                rowSpacing: 6

                Text {
                    text: "QUALITY"
                    color: "#969aa2"
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    horizontalAlignment: Text.AlignRight
                    Layout.preferredWidth: 190
                }
                PlaybackComboBox {
                    id: qualityCombo
                    model: qualityOptions
                    textRole: "label"
                    valueRole: "id"
                    enabled: qualityCombo.count > 1
                    currentIndex: optionIndex(qualityOptions, appState ? appState.playbackQuality : "original", 0)
                    onActivated: {
                        if (!appState || currentValue === appState.playbackQuality)
                            return
                        pendingSeekAfterSourceMs = video.position || 0
                        appState.setPlaybackQuality(currentValue)
                        resetAutoHide()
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
                PlaybackComboBox {
                    id: audioCombo
                    model: audioTrackOptions
                    textRole: "label"
                    valueRole: "value"
                    enabled: audioCombo.count > 1
                    currentIndex: optionIndex(audioTrackOptions, appState ? appState.playbackAudioStreamId : video.currentAudioId, 0)
                    onActivated: setAudioOption(currentIndex)
                }

                Text {
                    text: "SUBTITLES"
                    color: "#969aa2"
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    horizontalAlignment: Text.AlignRight
                    Layout.preferredWidth: 190
                }
                PlaybackComboBox {
                    id: subtitleCombo
                    model: subtitleTrackOptions
                    textRole: "label"
                    valueRole: "value"
                    enabled: subtitleCombo.count > 1
                    currentIndex: optionIndex(subtitleTrackOptions, appState ? appState.playbackSubtitleStreamId : video.currentSubtitleId, 0)
                    onActivated: setSubtitleOption(currentIndex)
                }

                Text {
                    text: "SUBTITLE COLOR"
                    color: "#969aa2"
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    horizontalAlignment: Text.AlignRight
                    Layout.preferredWidth: 190
                }
                PlaybackComboBox {
                    id: subColorCombo
                    model: subtitleColorOptions
                    textRole: "label"
                    valueRole: "value"
                    enabled: subColorCombo.count > 1 && video.currentSubtitleId !== "no"
                    currentIndex: optionIndex(subtitleColorOptions, video.subtitleColor, 0)
                    onActivated: {
                        video.mpvSetSubtitleColor(currentValue)
                        resetAutoHide()
                    }
                }

                Text {
                    text: "SUBTITLE POSITION"
                    color: "#969aa2"
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    horizontalAlignment: Text.AlignRight
                    Layout.preferredWidth: 190
                }
                PlaybackComboBox {
                    id: subPosCombo
                    model: subtitlePositionOptions
                    textRole: "label"
                    valueRole: "value"
                    enabled: subPosCombo.count > 1 && video.currentSubtitleId !== "no"
                    currentIndex: optionIndex(subtitlePositionOptions, video.subtitlePosition, 0)
                    onActivated: {
                        video.mpvSetSubtitlePosition(currentValue)
                        resetAutoHide()
                    }
                }

                Text {
                    text: "SUBTITLE SIZE"
                    color: "#969aa2"
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    horizontalAlignment: Text.AlignRight
                    Layout.preferredWidth: 190
                }
                PlaybackComboBox {
                    id: subScaleCombo
                    model: subtitleScaleOptions
                    textRole: "label"
                    valueRole: "value"
                    enabled: subScaleCombo.count > 1 && video.currentSubtitleId !== "no"
                    currentIndex: optionIndex(subtitleScaleOptions, video.subtitleScale, 1)
                    onActivated: {
                        video.mpvSetSubtitleScale(currentValue)
                        resetAutoHide()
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
                PlaybackComboBox {
                    id: speedCombo
                    model: speedOptions
                    textRole: "label"
                    valueRole: "value"
                    enabled: speedCombo.count > 1
                    currentIndex: optionIndex(speedOptions, video.speed, 2)
                    onActivated: {
                        video.mpvSetSpeed(currentValue)
                        resetAutoHide()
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
                    visible: queueItems.length > 0
                    width: 58
                    height: 30
                    radius: 15
                    color: clearQueueHover.hovered ? "#303137" : "transparent"
                    border.color: "#3e424a"
                    border.width: 1
                    HoverHandler { id: clearQueueHover }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            appState.clearPlayQueue()
                            resetAutoHide()
                        }
                    }
                    Text {
                        anchors.centerIn: parent
                        text: "Clear"
                        color: "#c6c8cd"
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }
                }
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
                            id: queueRow
                            property int queueIndex: index
                            property bool dragging: playerRoot.draggingQueueIndex === queueIndex
                            property bool removing: playerRoot.queueRemovingIndex === queueIndex
                            property real dragDeltaX: 0
                            property real dragDeltaY: 0
                            property real slideX: 0
                            property string dragMode: ""
                            width: queueColumn.width
                            height: 72
                            radius: 8
                            color: "transparent"
                            border.color: "transparent"
                            border.width: 0
                            z: dragging ? 20 : (playerRoot.queueRowDisplacement(queueIndex) !== 0 ? 5 : 0)
                            opacity: removing ? 0.0 : (dragging ? 0.92 : 1.0)
                            transform: Translate {
                                id: queueRowTranslate
                                y: queueRow.dragging ? queueRow.dragDeltaY : playerRoot.queueRowDisplacement(queueRow.queueIndex)
                                Behavior on y { NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }
                            }

                            Behavior on opacity { NumberAnimation { duration: 120 } }

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.right: parent.right
                                anchors.rightMargin: 8
                                height: 46
                                width: 62
                                radius: 8
                                color: "#8f2630"
                                opacity: queueRow.slideX < 0 ? Math.min(1.0, -queueRow.slideX / 76) : 0.0
                                z: 0

                                Text {
                                    anchors.centerIn: parent
                                    text: "DELETE"
                                    color: "#fff1f2"
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    enabled: queueRow.slideX < -40
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        queueRow.slideX = 0
                                        playerRoot.queueRemovingIndex = queueRow.queueIndex
                                        playerRoot.queuePendingRemoveIndex = queueRow.queueIndex
                                        queueRemoveAnimationTimer.restart()
                                        resetAutoHide()
                                    }
                                }
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: 8
                                color: queueRow.dragging ? "#30333b" : (index === appState.playQueueIndex ? "#2a2c32" : (queueItemHover.hovered ? "#24262c" : "#1b1d23"))
                                border.color: queueRow.dragging ? "#5a5f6a" : (index === appState.playQueueIndex ? "#4a4e57" : "transparent")
                                border.width: 1
                                z: 1
                                transform: Translate {
                                    x: queueRow.slideX
                                    Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }
                                }
                            }

                            RowLayout {
                                z: 2
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 10
                                transform: Translate {
                                    x: queueRow.slideX
                                    Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }
                                }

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

                                Rectangle {
                                    Layout.preferredWidth: 18
                                    Layout.preferredHeight: 34
                                    Layout.alignment: Qt.AlignVCenter
                                    color: "transparent"

                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 3
                                        Repeater {
                                            model: 3
                                            delegate: Rectangle {
                                                width: 10
                                                height: 2
                                                radius: 1
                                                color: dragHandleHover.hovered || dragHandleMouse.pressed ? "#f1b66a" : "#8e929a"
                                            }
                                        }
                                    }

                                    HoverHandler { id: dragHandleHover; cursorShape: Qt.OpenHandCursor }
                                    MouseArea {
                                        id: dragHandleMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                        preventStealing: true

                                        onPressed: function(mouse) {
                                            mouse.accepted = true
                                            queueRow.dragMode = ""
                                            playerRoot.draggingQueueIndex = queueRow.queueIndex
                                            playerRoot.queueDragTargetIndex = queueRow.queueIndex
                                            playerRoot.queueDragStartX = mapToItem(queueColumn, mouse.x, mouse.y).x
                                            playerRoot.queueDragStartY = mapToItem(queueColumn, mouse.x, mouse.y).y
                                            queueRow.dragDeltaY = 0
                                            resetAutoHide()
                                        }

                                        onPositionChanged: function(mouse) {
                                            if (!pressed || playerRoot.draggingQueueIndex < 0)
                                                return

                                            var queuePoint = mapToItem(queueColumn, mouse.x, mouse.y)
                                            var dx = queuePoint.x - playerRoot.queueDragStartX
                                            var dy = queuePoint.y - playerRoot.queueDragStartY
                                            if (queueRow.dragMode === "" && (Math.abs(dx) > 6 || Math.abs(dy) > 6))
                                                queueRow.dragMode = Math.abs(dx) > Math.abs(dy) ? "delete" : "reorder"

                                            if (queueRow.dragMode === "delete") {
                                                queueRow.slideX = Math.max(-76, Math.min(0, dx))
                                                queueRow.dragDeltaY = 0
                                                playerRoot.queueDragTargetIndex = queueRow.queueIndex
                                            } else {
                                                queueRow.dragDeltaY = dy
                                                playerRoot.queueDragTargetIndex = playerRoot.queueIndexAtY(queuePoint.y)
                                            }
                                            resetAutoHide()
                                        }

                                        onReleased: function(mouse) {
                                            if (playerRoot.draggingQueueIndex < 0)
                                                return

                                            var drawerPoint = mapToItem(queueDrawer, mouse.x, mouse.y)
                                            var fromIndex = playerRoot.draggingQueueIndex
                                            var targetIndex = playerRoot.queueDragTargetIndex
                                            var mode = queueRow.dragMode

                                            if (mode === "delete") {
                                                queueRow.slideX = queueRow.slideX < -38 ? -76 : 0
                                                playerRoot.draggingQueueIndex = -1
                                                playerRoot.queueDragTargetIndex = -1
                                                queueRow.dragDeltaY = 0
                                            } else if (targetIndex !== fromIndex) {
                                                playerRoot.draggingQueueIndex = -1
                                                playerRoot.queueDragTargetIndex = -1
                                                queueRow.dragDeltaY = 0
                                                appState.movePlayQueueItem(fromIndex, targetIndex)
                                            } else {
                                                playerRoot.draggingQueueIndex = -1
                                                playerRoot.queueDragTargetIndex = -1
                                                queueRow.dragDeltaY = 0
                                            }
                                            queueRow.dragMode = ""
                                            resetAutoHide()
                                        }

                                        onCanceled: {
                                            playerRoot.draggingQueueIndex = -1
                                            playerRoot.queueDragTargetIndex = -1
                                            queueRow.dragDeltaY = 0
                                            queueRow.dragMode = ""
                                        }
                                    }
                                }
                            }

                            HoverHandler { id: queueItemHover }
                            MouseArea {
                                z: 0
                                anchors.fill: parent
                                enabled: queueRow.slideX === 0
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
        var langMap = {
            eng: "English", spa: "Spanish", fra: "French", deu: "German",
            ita: "Italian", por: "Portuguese", rus: "Russian", jpn: "Japanese",
            kor: "Korean", zho: "Chinese", chi: "Chinese", ara: "Arabic",
            hin: "Hindi", tur: "Turkish", pol: "Polish", nld: "Dutch", dut: "Dutch",
            swe: "Swedish", nor: "Norwegian", dan: "Danish", fin: "Finnish",
            tha: "Thai", vie: "Vietnamese", ind: "Indonesian", msa: "Malay",
            ukr: "Ukrainian", ces: "Czech", cze: "Czech", hun: "Hungarian",
            ron: "Romanian", ell: "Greek", gre: "Greek", heb: "Hebrew",
            bul: "Bulgarian", slk: "Slovak", slo: "Slovak", hrv: "Croatian",
            srp: "Serbian", cat: "Catalan", eus: "Basque", glg: "Galician",
            ben: "Bengali", tam: "Tamil", tel: "Telugu", mar: "Marathi",
            guj: "Gujarati", kan: "Kannada", mal: "Malayalam", pan: "Punjabi",
            urd: "Urdu", fas: "Persian", per: "Persian", fil: "Filipino",
            unknown: "", und: ""
        }
        var codecMap = {
            aac: "AAC", ac3: "Dolby Digital", eac3: "Dolby Digital+",
            "e-ac-3": "Dolby Digital+", "eac-3": "Dolby Digital+",
            dts: "DTS", "dts-hd": "DTS-HD", dtshd: "DTS-HD",
            truehd: "Dolby TrueHD", true_hd: "Dolby TrueHD",
            flac: "FLAC", opus: "Opus", vorbis: "Vorbis",
            mp3: "MP3", "mp2": "MP2", mp1: "MP1",
            pcm_s16le: "PCM", pcm_s24le: "PCM", pcm: "PCM",
            wmapro: "WMA Pro", wma: "WMA",
            alac: "ALAC", ape: "APE",
            subrip: "SRT", srt: "SRT", ass: "ASS", ssa: "SSA",
            webvtt: "WebVTT", vtt: "WebVTT",
            mov_text: "TX3G", "mov-text": "TX3G",
            dvb_subtitle: "DVB Sub", dvb_teletext: "DVB Text",
            hdmv_pgs_subtitle: "PGS", pgs: "PGS",
            dvd_subtitle: "VobSub", vobsub: "VobSub",
            xsub: "XSUB"
        }

        var parts = []
        if (track.title) parts.push(track.title)
        var lang = track.lang || track.languageCode || track.language || ""
        var langName = lang ? (langMap[lang.toLowerCase()] || lang.toUpperCase()) : ""
        if (langName) parts.push(langName)
        var codecName = track.codec ? (codecMap[track.codec.toLowerCase().replace(/[^a-z0-9]/g, "")] || track.codec.toUpperCase()) : ""
        if (codecName) parts.push(codecName)
        if (track.forced) parts.push("Forced")
        if (track.external) parts.push("External")
        return parts.length > 0 ? parts.join("  \u2022  ") : fallback
    }

    function mpvTrackIdForPlexStream(stream, type, index) {
        var source = type === "audio" ? audioTracks : subtitleTracks
        if (index >= 0 && index < source.length)
            return source[index].id || ""

        var streamLang = (stream.languageCode || stream.lang || "").toLowerCase()
        var streamCodec = (stream.codec || "").toLowerCase().replace(/[^a-z0-9]/g, "")
        for (var i = 0; i < source.length; i++) {
            var track = source[i]
            var trackLang = (track.lang || "").toLowerCase()
            var trackCodec = (track.codec || "").toLowerCase().replace(/[^a-z0-9]/g, "")
            if (streamLang.length > 0 && streamLang !== trackLang)
                continue
            if (streamCodec.length > 0 && trackCodec.length > 0 && streamCodec !== trackCodec)
                continue
            return track.id || ""
        }
        return index >= 0 ? String(index + 1) : ""
    }

    function optionMpvValue(options, index) {
        if (index < 0 || index >= options.length)
            return ""
        var option = options[index]
        if (option.mpvValue !== undefined)
            return option.mpvValue
        return option.value || ""
    }

    function clearPendingInitialTrackSelection() {
        pendingInitialAudioPlexId = ""
        pendingInitialSubtitlePlexId = ""
        pendingInitialSourceUrl = ""
    }

    function queueInitialTrackSelection() {
        if (!appState || appState.playbackQuality !== "original") {
            clearPendingInitialTrackSelection()
            return
        }

        pendingInitialAudioPlexId = appState.playbackAudioStreamId || ""
        pendingInitialSubtitlePlexId = appState.playbackSubtitleStreamId || "0"
        pendingInitialSourceUrl = appState.playbackStreamUrl || ""
        debugLog("QML queued initial track selection", "audioPlexStreamID", pendingInitialAudioPlexId, "subtitlePlexStreamID", pendingInitialSubtitlePlexId, "source", pendingInitialSourceUrl)
    }

    function pendingInitialAudioMpvId() {
        if (pendingInitialAudioPlexId === "")
            return ""
        var audioIndex = optionIndex(audioTrackOptions, pendingInitialAudioPlexId, -1)
        return audioIndex >= 0 ? optionMpvValue(audioTrackOptions, audioIndex) : ""
    }

    function pendingInitialSubtitleMpvId() {
        if (pendingInitialSubtitlePlexId === "")
            return ""
        if (pendingInitialSubtitlePlexId === "0")
            return "no"
        var subtitleIndex = optionIndex(subtitleTrackOptions, pendingInitialSubtitlePlexId, -1)
        return subtitleIndex >= 0 ? optionMpvValue(subtitleTrackOptions, subtitleIndex) : ""
    }

    function applyPendingInitialTrackSelection() {
        if (!appState || appState.playbackQuality !== "original" || pendingInitialSourceUrl === "")
            return
        if (pendingInitialSourceUrl !== appState.playbackStreamUrl) {
            debugLog("QML dropping stale initial track selection", "pendingSource", pendingInitialSourceUrl, "currentSource", appState.playbackStreamUrl)
            clearPendingInitialTrackSelection()
            return
        }
        if (String(video.source || "") !== pendingInitialSourceUrl) {
            debugLog("QML dropping initial track selection for inactive video source", "pendingSource", pendingInitialSourceUrl, "videoSource", String(video.source || ""))
            clearPendingInitialTrackSelection()
            return
        }

        if (pendingInitialAudioPlexId !== "") {
            var audioIndex = optionIndex(audioTrackOptions, pendingInitialAudioPlexId, -1)
            if (audioIndex >= 0) {
                var audioMpvValue = optionMpvValue(audioTrackOptions, audioIndex)
                if (audioMpvValue !== "") {
                    debugLog("QML applying initial audio track", "plexStreamID", pendingInitialAudioPlexId, "mpvTrackID", audioMpvValue)
                    video.mpvSelectAudioTrack(audioMpvValue)
                    pendingInitialAudioPlexId = ""
                }
            }
        }

        if (pendingInitialSubtitlePlexId !== "") {
            if (pendingInitialSubtitlePlexId === "0") {
                debugLog("QML applying initial subtitle track", "plexStreamID", pendingInitialSubtitlePlexId, "mpvTrackID", "no")
                video.mpvSelectSubtitleTrack("no")
                pendingInitialSubtitlePlexId = ""
            } else {
                var subtitleIndex = optionIndex(subtitleTrackOptions, pendingInitialSubtitlePlexId, -1)
                if (subtitleIndex >= 0) {
                    var subtitleMpvValue = optionMpvValue(subtitleTrackOptions, subtitleIndex)
                    if (subtitleMpvValue !== "") {
                        debugLog("QML applying initial subtitle track", "plexStreamID", pendingInitialSubtitlePlexId, "mpvTrackID", subtitleMpvValue)
                        video.mpvSelectSubtitleTrack(subtitleMpvValue)
                        pendingInitialSubtitlePlexId = ""
                    }
                }
            }
        }

        if (pendingInitialAudioPlexId === "" && pendingInitialSubtitlePlexId === "")
            pendingInitialSourceUrl = ""
    }

    function chapterLabel(chapter) {
        var title = chapter.title || ("Chapter " + ((chapter.index || 0) + 1))
        if (chapter.time === undefined)
            return title
        return formatTime(Math.round(chapter.time * 1000)) + "  \u2022  " + title
    }

    function chapterThumbUrl(chapter) {
        if (!chapter || !helpers)
            return ""
        var thumb = chapter.thumb || chapter.thumbnail || chapter.art || ""
        if (thumb.length === 0)
            return ""
        return helpers.plexImageUrl(thumb, 320, 180)
    }

    function selectChapter(chapter) {
        if (!chapter)
            return
        var time = Number(chapter.time)
        if (isFinite(time)) {
            video.mpvSeek(Math.round(time * 1000))
            return
        }
        video.mpvSelectChapter(chapter.index || 0)
    }

    function optionIndex(options, value, fallback) {
        for (var i = 0; i < options.length; i++) {
            if (options[i].value === value || options[i].id === value)
                return i
            if (typeof options[i].value === "number" && Math.abs(options[i].value - value) < 0.01)
                return i
        }
        return fallback
    }

    function setAudioOption(index) {
        if (index < 0 || index >= audioTrackOptions.length)
            return
        var option = audioTrackOptions[index]
        var mpvValue = optionMpvValue(audioTrackOptions, index)
        debugLog("QML audio selection activated", "plexStreamID", option.value, "mpvTrackID", mpvValue, "quality", appState ? appState.playbackQuality : "")
        pendingInitialAudioPlexId = ""
        if (pendingInitialSubtitlePlexId === "")
            pendingInitialSourceUrl = ""
        if (appState && option.value !== "") {
            if (appState.playbackQuality.indexOf("transcode:") === 0)
                pendingSeekAfterSourceMs = video.position || 0
            appState.selectPlaybackAudioStream(option.value, mpvValue, video.position || 0, video.duration || 0)
        }
        if ((!appState || appState.playbackQuality === "original") && mpvValue !== "")
            video.mpvSelectAudioTrack(mpvValue)
        resetAutoHide()
    }

    function setSubtitleOption(index) {
        if (index < 0 || index >= subtitleTrackOptions.length)
            return
        var option = subtitleTrackOptions[index]
        var mpvValue = optionMpvValue(subtitleTrackOptions, index)
        debugLog("QML subtitle selection activated", "plexStreamID", option.value, "mpvTrackID", mpvValue, "quality", appState ? appState.playbackQuality : "")
        pendingInitialSubtitlePlexId = ""
        if (pendingInitialAudioPlexId === "")
            pendingInitialSourceUrl = ""
        if (appState) {
            if (appState.playbackQuality.indexOf("transcode:") === 0)
                pendingSeekAfterSourceMs = video.position || 0
            appState.selectPlaybackSubtitleStream(option.value, mpvValue, video.position || 0, video.duration || 0)
        }
        if (!appState || appState.playbackQuality === "original")
            video.mpvSelectSubtitleTrack(mpvValue)
        resetAutoHide()
    }

    function cycleOption(options, currentValue, direction) {
        if (!options || options.length < 2)
            return -1
        var current = optionIndex(options, currentValue, 0)
        return (current + direction + options.length) % options.length
    }

    function cycleAudioTrack(direction) {
        var index = cycleOption(audioTrackOptions, appState ? appState.playbackAudioStreamId : video.currentAudioId, direction)
        if (index >= 0)
            setAudioOption(index)
    }

    function cycleSubtitleTrack(direction) {
        var index = cycleOption(subtitleTrackOptions, appState ? appState.playbackSubtitleStreamId : video.currentSubtitleId, direction)
        if (index >= 0)
            setSubtitleOption(index)
    }

    function adjustPlaybackSpeed(direction) {
        var index = cycleOption(speedOptions, video.speed, direction)
        if (index >= 0) {
            video.mpvSetSpeed(speedOptions[index].value)
            resetAutoHide()
        }
    }

    function changeVolume(delta) {
        video.mpvSetVolume(Math.max(0, Math.min(100, (video.volume || 0) + delta)))
        resetAutoHide()
    }

    function toggleMute() {
        video.mpvSetVolume(video.volume > 0 ? 0 : 100)
        resetAutoHide()
    }

    function togglePlayback() {
        if (video.playing) video.mpvPause(); else video.mpvPlay()
        resetAutoHide()
    }

    Shortcut {
        enabled: playerRoot.visible && !playerRoot.minimized
        sequence: "Space"
        context: Qt.ApplicationShortcut
        onActivated: playerRoot.togglePlayback()
    }

    Keys.onPressed: function(event) {
        if (event.key === Qt.Key_MediaPlay) {
            event.accepted = true
            togglePlayback()
        } else if (event.key === Qt.Key_K) {
            event.accepted = true
            togglePlayback()
        } else if (event.key === Qt.Key_Left) {
            event.accepted = true
            video.mpvSkipBack(10000)
        } else if (event.key === Qt.Key_Right) {
            event.accepted = true
            video.mpvSkipForward(30000)
        } else if (event.key === Qt.Key_Up) {
            event.accepted = true
            changeVolume(5)
        } else if (event.key === Qt.Key_Down) {
            event.accepted = true
            changeVolume(-5)
        } else if (event.key === Qt.Key_M) {
            event.accepted = true
            toggleMute()
        } else if (event.key === Qt.Key_F) {
            event.accepted = true
            toggleFullscreen()
            resetAutoHide()
        } else if (event.key === Qt.Key_A) {
            event.accepted = true
            cycleAudioTrack(1)
        } else if (event.key === Qt.Key_S) {
            event.accepted = true
            cycleSubtitleTrack(1)
        } else if (event.key === Qt.Key_C) {
            event.accepted = true
            video.mpvChapterNext()
            resetAutoHide()
        } else if (event.key === Qt.Key_BracketLeft) {
            event.accepted = true
            adjustPlaybackSpeed(-1)
        } else if (event.key === Qt.Key_BracketRight) {
            event.accepted = true
            adjustPlaybackSpeed(1)
        } else if (event.key === Qt.Key_Escape) {
            event.accepted = true
            if (settingsDrawerOpen || queueDrawerOpen || chapterDrawerOpen) {
                settingsDrawerOpen = false
                queueDrawerOpen = false
                chapterDrawerOpen = false
            } else if (fullscreen) {
                toggleFullscreen()
            } else {
                close()
            }
        }
        resetAutoHide()
    }

    Rectangle {
        id: resumeOverlay
        anchors.centerIn: parent
        width: 400
        height: 210
        radius: 10
        color: "#e01c2633"
        border.color: "#3a4859"
        border.width: 1
        visible: playerRoot.resumeDialogOpen
        z: 5

        ColumnLayout {
            id: resumeColumn
            anchors.fill: parent
            spacing: 0

            Text {
                Layout.topMargin: 20
                Layout.leftMargin: 24
                Layout.rightMargin: 24
                text: "Resume Playback"
                color: "#f0f2f5"
                font.pixelSize: 16
                font.weight: Font.DemiBold
            }

            Item { Layout.preferredHeight: 16 }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 56
                Layout.leftMargin: 8
                Layout.rightMargin: 8
                radius: 8
                color: resumeOpt1Hover.hovered ? "#253243" : "transparent"
                HoverHandler { id: resumeOpt1Hover; cursorShape: Qt.PointingHandCursor }
                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        playerRoot.resumeDialogOpen = false
                        appState.commitResumePlayback(false)
                        resetAutoHide()
                    }
                }
                RowLayout {
                    anchors.left: parent.left
                    anchors.leftMargin: 18
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 14
                    Text {
                        text: "↺"
                        color: "#e5a00d"
                        font.pixelSize: 18
                    }
                    ColumnLayout {
                        spacing: 2
                        Text {
                            text: "Resume from " + resumeTimeText
                            color: "#e5f0ff"
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                        }
                        Text {
                            text: resumeRemainingText
                            color: "#7f90a6"
                            font.pixelSize: 12
                            visible: resumeRemainingText.length > 0
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 48
                Layout.leftMargin: 8
                Layout.rightMargin: 8
                Layout.bottomMargin: 8
                radius: 8
                color: resumeOpt2Hover.hovered ? "#253243" : "transparent"
                HoverHandler { id: resumeOpt2Hover; cursorShape: Qt.PointingHandCursor }
                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        playerRoot.resumeDialogOpen = false
                        appState.commitResumePlayback(true)
                        resetAutoHide()
                    }
                }
                RowLayout {
                    anchors.left: parent.left
                    anchors.leftMargin: 18
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 14
                    Text {
                        text: "▶"
                        color: "#6b7f96"
                        font.pixelSize: 16
                    }
                    Text {
                        text: "Start from the beginning"
                        color: "#bcc6d4"
                        font.pixelSize: 14
                        font.weight: Font.DemiBold
                    }
                }
            }
        }
    }

    property string resumeTimeText: {
        if (!appState || appState.resumeOffsetMs <= 0) return ""
        const totalSec = Math.floor(appState.resumeOffsetMs / 1000)
        const h = Math.floor(totalSec / 3600)
        const m = Math.floor((totalSec % 3600) / 60)
        const s = totalSec % 60
        const pad = function(n) { return n < 10 ? "0" + n : n }
        return h > 0 ? h + ":" + pad(m) + ":" + pad(s) : m + ":" + pad(s)
    }
    property string resumeRemainingText: {
        if (!appState || appState.resumeOffsetMs <= 0 || video.duration <= 0) return ""
        const remainingMs = video.duration - appState.resumeOffsetMs
        if (remainingMs <= 0) return ""
        const remSec = Math.floor(remainingMs / 1000)
        const remH = Math.floor(remSec / 3600)
        const remM = Math.floor((remSec % 3600) / 60)
        if (remH > 0) return remH + "hr " + remM + "min left"
        return remM + "min left"
    }
}
