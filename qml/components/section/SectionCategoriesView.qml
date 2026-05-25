import QtQuick
import QtQuick.Layouts

GridLayout {
    id: root

    property var helpers
    property var categories: []
    property var state
    property real availableWidth: width

    signal categorySelected(var category)

    Layout.fillWidth: true
    columns: Math.max(1, Math.floor(availableWidth / (helpers ? helpers.dp(340) : 340)))
    columnSpacing: helpers ? helpers.dp(22) : 22
    rowSpacing: helpers ? helpers.dp(22) : 22

    Repeater {
        model: root.categories

        delegate: Rectangle {
            visible: !!(modelData.key && (modelData.title || modelData.tag))
            property real cellWidth: root.helpers ? root.helpers.dp(318) : 318
            Layout.preferredWidth: cellWidth
            Layout.preferredHeight: root.helpers ? root.helpers.dp(160) : 160
            radius: root.helpers ? root.helpers.dp(8) : 8
            color: categoryHover.hovered ? "#26354a" : "#1a2430"
            border.color: categoryHover.hovered ? "#f1b66a" : "#2a3545"
            border.width: 1
            clip: true

            Image {
                anchors.fill: parent
                source: root.state ? root.state.categoryImageUrl(modelData) : ""
                fillMode: Image.PreserveAspectCrop
                opacity: 0.45
            }

            Rectangle {
                anchors.fill: parent
                color: "#15212c"
                opacity: 0.58
            }

            Text {
                anchors.centerIn: parent
                text: modelData.title || modelData.tag || ""
                color: "#eef2f7"
                font.pixelSize: root.helpers ? root.helpers.sp(22) : 22
                font.weight: Font.DemiBold
            }

            HoverHandler { id: categoryHover }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.categorySelected(modelData)
            }
        }
    }
}
