import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root
    property var detail: null
    property var helpers
    property bool compact: false

    visible: tags.length > 0
    Layout.fillWidth: true
    spacing: 0

    property var tags: {
        if (!detail || !detail.Media || detail.Media.length === 0) return []
        var result = []
        var m = detail.Media[0]
        if (m.videoResolution) result.push({ tag: m.videoResolution, type: "video" })
        if (m.videoCodec) result.push({ tag: m.videoCodec.toUpperCase(), type: "video" })
        if (m.audioCodec) result.push({ tag: m.audioCodec.toUpperCase(), type: "audio" })
        if (m.audioChannels) result.push({ tag: m.audioChannels + " ch", type: "audio" })
        if (m.Part && m.Part.length > 0 && m.Part[0].Stream) {
            var subs = []
            for (var i = 0; i < m.Part[0].Stream.length; i++) {
                var stream = m.Part[0].Stream[i]
                if (stream.streamType === 3 && stream.title)
                    subs.push(stream.title)
            }
            if (subs.length > 0) result.push({ tag: "Sub: " + subs.join(", "), type: "sub" })
        }
        return result
    }

    Flow {
        Layout.fillWidth: true
        spacing: root.compact ? 6 : 8
        Repeater {
            model: root.tags
            delegate: Rectangle {
                height: root.helpers ? root.helpers.dp(root.compact ? 22 : 26) : (root.compact ? 22 : 26)
                radius: root.helpers ? root.helpers.dp(5) : 5
                width: tagText.implicitWidth + (root.helpers ? root.helpers.dp(root.compact ? 12 : 16) : (root.compact ? 12 : 16))
                color: modelData.type === "video" ? "#16202e" : (modelData.type === "audio" ? "#1e2218" : "#1e1a22")
                border.color: modelData.type === "video" ? "#2a3a50" : (modelData.type === "audio" ? "#3a4020" : "#2a2036")
                border.width: 1
                Text {
                    id: tagText
                    anchors.centerIn: parent
                    text: modelData.tag
                    color: "#b4c4d6"
                    font.pixelSize: root.helpers ? root.helpers.sp(root.compact ? 10 : 11) : (root.compact ? 10 : 11)
                }
            }
        }
    }
}
