import QtQuick
import Qt5Compat.GraphicalEffects
import QtQuick.Layouts

ColumnLayout {
    id: root
    property var detail: null
    property var helpers
    signal personSelected(var person)

    visible: people.length > 0
    Layout.fillWidth: true
    spacing: 12

    property var people: {
        var list = []
        if (detail) {
            appendPeople(list, detail.Director, "director", "Director")
            appendPeople(list, detail.Role, "role", "Actor", 15)
            appendPeople(list, detail.Writer, "writer", "Writer")
            appendPeople(list, detail.Producer, "producer", "Producer")
        }
        return list
    }

    function appendPeople(list, tags, subtype, category, limit) {
        if (!tags || !tags.length)
            return

        var count = limit ? Math.min(tags.length, limit) : tags.length
        for (var i = 0; i < count; i++)
            list.push(personFromTag(tags[i], subtype, category))
    }

    function roleText(tag, subtype, category) {
        if (subtype === "role") {
            var character = tag.role || ""
            return character.length > 0 ? category + " - " + character : category
        }
        return category
    }

    function personFromTag(tag, subtype, category) {
        var character = tag.role || ""
        return {
            item_kind: "person",
            item_subtype: subtype,
            id: tag.id || "",
            tagKey: tag.tagKey || "",
            tag_key: tag.tagKey || "",
            filter: tag.filter || "",
            title: tag.tag || tag.title || "",
            role: roleText(tag, subtype, category),
            creditCategory: category,
            creditRole: character,
            thumb: tag.thumb || ""
        }
    }

    function initials(name) {
        var trimmed = (name || "").trim()
        if (trimmed.length === 0)
            return "?"

        var parts = trimmed.split(/\s+/)
        if (parts.length >= 2)
            return (parts[0].charAt(0) + parts[parts.length - 1].charAt(0)).toUpperCase()

        return trimmed.substring(0, Math.min(2, trimmed.length)).toUpperCase()
    }

    Text {
        text: "Cast & Crew"
        color: "#eef2f7"
        font.pixelSize: root.helpers ? root.helpers.sp(18) : 18
        font.weight: Font.DemiBold
    }

    Flickable {
        Layout.fillWidth: true
        Layout.preferredHeight: root.helpers ? root.helpers.dp(210) : 210
        contentWidth: castRow.implicitWidth
        contentHeight: root.helpers ? root.helpers.dp(210) : 210
        clip: true
        interactive: true

        Row {
            id: castRow
            spacing: 14
            Repeater {
                model: root.people
                delegate: Item {
                    width: root.helpers ? root.helpers.dp(112) : 112
                    height: root.helpers ? root.helpers.dp(200) : 200

                    Rectangle {
                        anchors.top: parent.top
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: root.helpers ? root.helpers.dp(105) : 105
                        height: root.helpers ? root.helpers.dp(105) : 105
                        radius: width / 2
                        color: "#1a2331"
                        border.color: personHover.hovered ? "#4a6580" : "#2a3545"
                        border.width: 1
                        clip: true

                        Image {
                            id: personPhoto
                            anchors.fill: parent
                            source: modelData.thumb && root.helpers ? root.helpers.plexImageUrl(modelData.thumb, 210, 210) : ""
                            sourceSize: Qt.size(width, height)
                            fillMode: Image.PreserveAspectCrop
                            smooth: true
                            visible: false
                        }

                        Rectangle {
                            id: circularMask
                            width: parent.width
                            height: parent.height
                            radius: width / 2
                            color: "white"
                            antialiasing: true
                            visible: false
                        }

                        OpacityMask {
                            anchors.fill: parent
                            source: personPhoto
                            maskSource: circularMask
                            visible: !!(modelData.thumb && modelData.thumb.length > 0)
                        }

                        Text {
                            anchors.centerIn: parent
                            text: root.initials(modelData.title)
                            color: "#5a6b7f"
                            font.pixelSize: root.helpers ? root.helpers.sp(30) : 30
                            font.weight: Font.DemiBold
                            visible: !(modelData.thumb && modelData.thumb.length > 0)
                        }
                        HoverHandler { id: personHover }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.personSelected(modelData)
                        }
                    }

                    Text {
                        anchors.top: parent.top
                        anchors.topMargin: root.helpers ? root.helpers.dp(114) : 114
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: modelData.title || ""
                        color: "#dbe3ed"
                        font.pixelSize: root.helpers ? root.helpers.sp(11) : 11
                        elide: Text.ElideRight
                        maximumLineCount: 2
                        wrapMode: Text.WordWrap
                        width: root.helpers ? root.helpers.dp(108) : 108
                        horizontalAlignment: Text.AlignHCenter
                    }

                    Text {
                        anchors.top: parent.top
                        anchors.topMargin: root.helpers ? root.helpers.dp(158) : 158
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: modelData.role || ""
                        color: "#6b7f96"
                        font.pixelSize: root.helpers ? root.helpers.sp(10) : 10
                        elide: Text.ElideRight
                        maximumLineCount: 2
                        wrapMode: Text.WordWrap
                        width: root.helpers ? root.helpers.dp(108) : 108
                        horizontalAlignment: Text.AlignHCenter
                    }
                }
            }
        }
    }
}
