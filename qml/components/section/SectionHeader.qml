import QtQuick
import QtQuick.Layouts

Item {
    id: root

    property var helpers
    property string title: "Library"
    property string serverName: ""
    property string activeTab: "recommended"
    property var tabs: [
        { title: "Recommended", tab: "recommended" },
        { title: "Library", tab: "library" },
        { title: "Categories", tab: "categories" }
    ]

    signal tabSelected(string tab)

    Layout.fillWidth: true
    Layout.preferredHeight: helpers ? helpers.dp(34) : 34

    Column {
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: root.helpers ? root.helpers.dp(220) : 220
        spacing: 0

        Text {
            width: parent.width
            text: root.title
            color: "#eef2f7"
            font.pixelSize: root.helpers ? root.helpers.sp(15) : 15
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }

        Text {
            width: parent.width
            text: root.serverName
            color: "#7f8fa3"
            font.pixelSize: root.helpers ? root.helpers.sp(11) : 11
            visible: text.length > 0
            elide: Text.ElideRight
        }
    }

    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        spacing: 24

        Repeater {
            model: root.tabs

            delegate: Item {
                width: label.implicitWidth + 18
                height: root.helpers ? root.helpers.dp(30) : 30

                Text {
                    id: label
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.title
                    color: root.activeTab === modelData.tab ? "#f1b66a" : "#8d929c"
                    font.pixelSize: root.helpers ? root.helpers.sp(12) : 12
                    font.weight: Font.DemiBold
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 2
                    color: root.activeTab === modelData.tab ? "#f1b66a" : "transparent"
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.tabSelected(modelData.tab)
                }
            }
        }
    }
}
