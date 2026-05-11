import QtQuick

Item {
    id: root
    width: cardWidth
    height: cardHeight + titleHeight + (helpers ? helpers.dp(8) : 8)

    property var itemData: ({})
    property var helpers
    property int baseCardWidth: 132
    property int baseCardHeight: 190
    property int baseTitleHeight: 42
    property int cardWidth: helpers ? helpers.dp(baseCardWidth) : baseCardWidth
    property int cardHeight: helpers ? helpers.dp(baseCardHeight) : baseCardHeight
    property int titleHeight: helpers ? helpers.dp(baseTitleHeight) : baseTitleHeight
    signal activated(var key)

    Rectangle {
        id: posterRect
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: root.cardHeight
        radius: root.helpers ? root.helpers.dp(14) : 14
        color: "#1a2331"
        border.color: hoverHandler.hovered ? "#4a6580" : "#2a3545"
        border.width: 1
        clip: true
        scale: hoverHandler.hovered ? 1.05 : 1.0

        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutQuad } }
        Behavior on border.color { ColorAnimation { duration: 200 } }

        Image {
            anchors.fill: parent
            source: root.helpers ? root.helpers.posterUrl(root.itemData) : ""
            fillMode: Image.PreserveAspectCrop
        }

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: root.helpers ? root.helpers.dp(52) : 52
            radius: root.helpers ? root.helpers.dp(14) : 14
            gradient: Gradient {
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 1.0; color: "#0a0f16" }
            }
        }

        Rectangle {
            anchors.centerIn: parent
            width: root.helpers ? root.helpers.dp(48) : 48
            height: root.helpers ? root.helpers.dp(48) : 48
            radius: width / 2
            color: "#f1b66a"
            opacity: hoverHandler.hovered ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 150 } }
            Text { anchors.centerIn: parent; text: "▶"; color: "#1d1406"; font.pixelSize: root.helpers ? root.helpers.sp(18) : 18 }
        }

        Text {
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.leftMargin: root.helpers ? root.helpers.dp(10) : 10
            anchors.bottomMargin: root.helpers ? root.helpers.dp(12) : 12
            text: {
                if (!root.helpers) return ""
                var ep = root.helpers.formatEpisodeInfo(root.itemData)
                if (ep) return ep
                if (root.itemData.year) return root.itemData.year.toString()
                return root.itemData.media_type || ""
            }
            color: "#dbe3ed"
            font.pixelSize: root.helpers ? root.helpers.sp(13) : 13
        }

        HoverHandler { id: hoverHandler }
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: if (root.itemData.rating_key) root.activated(root.itemData.rating_key)
        }
    }

    Text {
        anchors.top: posterRect.bottom
        anchors.topMargin: root.helpers ? root.helpers.dp(8) : 8
        anchors.left: parent.left
        anchors.right: parent.right
        text: root.itemData.title || root.itemData.tag || ""
        color: "#b8c4d2"
        font.pixelSize: root.helpers ? root.helpers.sp(13) : 13
        elide: Text.ElideRight
        maximumLineCount: 2
        wrapMode: Text.WordWrap
        font.underline: titleHover.hovered
        HoverHandler { id: titleHover; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: if (root.itemData.rating_key) root.activated(root.itemData.rating_key) }
    }
}
