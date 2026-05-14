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
    property int titleHeight: (helpers ? helpers.dp(baseTitleHeight) : baseTitleHeight) + (helpers ? helpers.dp(12) : 12)
    property bool showParentTitle: false
    property string subtitle: ""
    signal activated(var key)
    signal personSelected(var person)

    function parentDisplayTitle() {
        if (!showParentTitle || !itemData)
            return ""

        return itemData.grandparent_title
            || itemData.grandparentTitle
            || itemData.parent_title
            || itemData.parentTitle
            || ""
    }

    function itemTitle() {
        return itemData ? (itemData.title || itemData.tag || "") : ""
    }

    function hasSplitTitle() {
        var title = itemTitle()
        var parentTitle = parentDisplayTitle()
        return parentTitle.length > 0 && title.length > 0 && parentTitle !== title
    }

    function isMusicItem() {
        if (!itemData) return false
        var t = itemData.media_type || itemData.item_subtype || ""
        return t === "track" || t === "album"
    }

    function isPersonItem() {
        if (!itemData) return false
        if (itemData.tagKey || itemData.id)
            return true
        var t = itemData.media_type || itemData.item_subtype || ""
        return t === "actor" || t === "director" || t === "artist" || t === "writer" || t === "producer" || t === "role"
    }

    function personObject() {
        if (!itemData) return {}
        var subtype = itemData.media_type || itemData.item_subtype || ""
        if (subtype === "tag" && root.subtitle)
            subtype = root.subtitle
        var p = {
            item_kind: "person",
            item_subtype: subtype,
            title: itemData.title || itemData.tag || "",
            thumb: itemData.thumb || ""
        }
        if (itemData.id) p.id = itemData.id
        if (itemData.tagKey) p.tagKey = itemData.tagKey
        if (itemData.key) {
            p.key = itemData.key
            if (!p.tagKey) {
                var idx = itemData.key.indexOf("=")
                if (idx >= 0)
                    p.tagKey = itemData.key.substring(idx + 1)
            }
        }
        if (!p.tagKey && itemData.id) p.tagKey = itemData.id
        return p
    }

    function handleClick() {
        if (!itemData) return
        var ratingKey = (itemData.rating_key || itemData.ratingKey || "").toString()
        if ((ratingKey.length === 0 || ratingKey === "0") && itemData.key) {
            var match = itemData.key.toString().match(/\/library\/metadata\/([0-9]+)/)
            if (match && match.length > 1)
                ratingKey = match[1]
        }
        if (ratingKey.length > 0 && ratingKey !== "0") {
            root.activated(ratingKey)
        } else if (itemData.key) {
            root.activated("")
        } else if (isPersonItem()) {
            root.personSelected(personObject())
        }
    }

    function firstLineTitle() {
        if (!hasSplitTitle()) return itemTitle()
        if (isMusicItem()) return itemTitle()
        return parentDisplayTitle()
    }

    function secondLineTitle() {
        if (!hasSplitTitle()) return ""
        if (isMusicItem()) return parentDisplayTitle()
        return itemTitle()
    }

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

         HoverHandler { id: hoverHandler }
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.handleClick()
        }
    }

    Item {
        anchors.top: posterRect.bottom
        anchors.topMargin: root.helpers ? root.helpers.dp(8) : 8
        anchors.left: parent.left
        anchors.right: parent.right
        height: root.titleHeight

        Column {
            anchors.fill: parent
            spacing: root.helpers ? root.helpers.dp(1) : 1

            Text {
                width: parent.width
                text: root.firstLineTitle()
                color: "#c7d1de"
                font.pixelSize: root.helpers ? root.helpers.sp(13) : 13
                elide: Text.ElideRight
                maximumLineCount: root.hasSplitTitle() ? 1 : 2
                wrapMode: root.hasSplitTitle() ? Text.NoWrap : Text.WrapAnywhere
                font.underline: titleHover.hovered
            }

            Text {
                width: parent.width
                visible: root.hasSplitTitle()
                text: root.secondLineTitle()
                color: "#7f8fa3"
                font.pixelSize: root.helpers ? root.helpers.sp(11) : 11
                elide: Text.ElideRight
                maximumLineCount: 1
                wrapMode: Text.WrapAnywhere
                font.underline: titleHover.hovered
            }

            Text {
                width: parent.width
                text: {
                    if (root.subtitle.length > 0) return root.subtitle
                    if (!root.helpers) return ""
                    var ep = root.helpers.formatEpisodeInfo(root.itemData)
                    if (ep) return ep
                    if (root.itemData.year) return root.itemData.year.toString()
                    return root.itemData.media_type || ""
                }
                color: "#7f8fa3"
                font.pixelSize: root.helpers ? root.helpers.sp(11) : 11
                elide: Text.ElideRight
                maximumLineCount: 1
            }
        }

        HoverHandler { id: titleHover; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: root.handleClick() }
    }
}
