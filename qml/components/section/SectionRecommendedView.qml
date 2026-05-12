import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import ".."

ColumnLayout {
    id: root

    property var helpers
    property var hubs: []

    signal itemActivated(var key)

    Layout.fillWidth: true
    spacing: 28

    Repeater {
        model: root.hubs

        delegate: ColumnLayout {
            Layout.fillWidth: true
            spacing: 14

            Text {
                text: modelData.title || ""
                color: "#eef2f7"
                font.pixelSize: root.helpers ? root.helpers.sp(20) : 20
                font.weight: Font.DemiBold
            }

            Flickable {
                Layout.fillWidth: true
                Layout.preferredHeight: root.helpers ? root.helpers.dp(245) : 245
                contentWidth: recRow.implicitWidth
                contentHeight: root.helpers ? root.helpers.dp(245) : 245
                clip: true

                Row {
                    id: recRow
                    spacing: 16

                    Repeater {
                        model: modelData.items || []

                        delegate: PosterCard {
                            itemData: modelData
                            helpers: root.helpers
                            showParentTitle: true
                            onActivated: function(key) { root.itemActivated(key) }
                        }
                    }
                }
            }
        }
    }

    Text {
        visible: root.hubs.length === 0
        text: "No recommendations available."
        color: "#7f8fa3"
        font.pixelSize: root.helpers ? root.helpers.sp(14) : 14
    }
}
