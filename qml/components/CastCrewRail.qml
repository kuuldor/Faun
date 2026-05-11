import QtQuick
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
        if (detail && detail.Director) {
            for (var i = 0; i < detail.Director.length; i++)
                list.push({ item_kind: "person", item_subtype: "director", title: detail.Director[i].tag, role: "Director", thumb: detail.Director[i].thumb || "" })
        }
        if (detail && detail.Role) {
            for (var j = 0; j < Math.min(detail.Role.length, 15); j++)
                list.push({ item_kind: "person", item_subtype: "role", title: detail.Role[j].tag, role: detail.Role[j].role || "", thumb: detail.Role[j].thumb || "" })
        }
        return list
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
                            anchors.fill: parent
                            source: modelData.thumb && root.helpers ? root.helpers.plexImageUrl(modelData.thumb, 210, 210) : ""
                            fillMode: Image.PreserveAspectCrop
                            visible: modelData.thumb && modelData.thumb.length > 0
                        }
                        Text {
                            anchors.centerIn: parent
                            text: modelData.title ? modelData.title.charAt(0).toUpperCase() : "?"
                            color: "#5a6b7f"
                            font.pixelSize: root.helpers ? root.helpers.sp(34) : 34
                            font.weight: Font.DemiBold
                            visible: !modelData.thumb || modelData.thumb.length === 0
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
                        maximumLineCount: 1
                        width: root.helpers ? root.helpers.dp(108) : 108
                        horizontalAlignment: Text.AlignHCenter
                    }
                }
            }
        }
    }
}
