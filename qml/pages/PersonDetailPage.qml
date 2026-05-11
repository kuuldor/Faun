import QtQuick
import QtQuick.Layouts

Item {
    id: root
    objectName: "personDetailPage"

    property var person: ({})
    property var helpers

    ColumnLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 28
        spacing: 18

        Rectangle {
        width: root.helpers ? root.helpers.dp(120) : 120
        height: root.helpers ? root.helpers.dp(120) : 120
        radius: width / 2
            color: "#1a2331"
            border.color: "#2a3545"
            border.width: 1
            clip: true
            Image {
                anchors.fill: parent
                source: root.person.thumb && root.helpers ? root.helpers.plexImageUrl(root.person.thumb, 240, 240) : ""
                fillMode: Image.PreserveAspectCrop
                visible: root.person.thumb && root.person.thumb.length > 0
            }
            Text {
                anchors.centerIn: parent
                text: root.person.title ? root.person.title.charAt(0).toUpperCase() : "?"
                color: "#5a6b7f"
                font.pixelSize: root.helpers ? root.helpers.sp(42) : 42
                font.weight: Font.DemiBold
                visible: !root.person.thumb || root.person.thumb.length === 0
            }
        }

        Text {
            text: root.person.title || "Person"
            color: "#eef2f7"
            font.pixelSize: root.helpers ? root.helpers.sp(28) : 28
            font.weight: Font.DemiBold
        }

        Text {
            text: root.person.role || root.person.item_subtype || ""
            color: "#8b9bb5"
            font.pixelSize: root.helpers ? root.helpers.sp(15) : 15
            visible: text.length > 0
        }
    }
}
