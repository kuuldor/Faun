import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

RowLayout {
    id: root

    property var state
    property var helpers

    Layout.fillWidth: true
    spacing: 14

    Connections {
        target: root.state
        function onFilterOptionsChanged() {
            if (root.state.pendingFilterKey.length > 0 && root.state.filterOptions.length > 0)
                filterValueMenu.open()
        }
    }

    ToolButton {
        visible: root.state.filterChoices.length > 0 || root.state.activeCategoryTitle.length > 0
        text: (root.state.activeCategoryTitle.length > 0 ? root.state.activeCategoryTitle : "All") + " ▾"
        font.family: "Arial"
        font.pixelSize: root.helpers ? root.helpers.sp(12) : 12
        font.weight: Font.DemiBold
        background: Rectangle { color: "transparent" }
        onClicked: shortcutMenu.open()

        Menu {
            id: shortcutMenu

            Repeater {
                model: root.state.shortcutMenuEntries()

                delegate: MenuItem {
                    property bool separator: modelData.type === "separator"
                    property bool selected: modelData.type === "allFilters" && root.state.activeCategoryTitle.length === 0
                    property var entryItem: modelData.item || ({})
                    text: {
                        if (modelData.type === "allFilters")
                            return "All"
                        if (modelData.type === "filter")
                            return entryItem.title || entryItem.filter || ""
                        if (modelData.type === "advanced")
                            return "Advanced Filters"
                        return root.state.displayTitle(entryItem.title || entryItem.key || "")
                    }
                    enabled: !separator && modelData.type !== "advanced"
                    height: separator ? (root.helpers ? root.helpers.dp(9) : 9) : implicitHeight

                    contentItem: Row {
                        visible: !separator
                        spacing: root.helpers ? root.helpers.dp(8) : 8
                        leftPadding: root.helpers ? root.helpers.dp(12) : 12
                        rightPadding: root.helpers ? root.helpers.dp(12) : 12

                        Text {
                            width: root.helpers ? root.helpers.dp(14) : 14
                            text: parent.parent.selected ? "✓" : ""
                            color: parent.parent.enabled ? "#d7dde6" : "#7f8fa3"
                            font.pixelSize: root.helpers ? root.helpers.sp(12) : 12
                            verticalAlignment: Text.AlignVCenter
                        }

                        Text {
                            text: parent.parent.text
                            color: parent.parent.enabled ? "#d7dde6" : "#7f8fa3"
                            font.pixelSize: root.helpers ? root.helpers.sp(12) : 12
                            verticalAlignment: Text.AlignVCenter
                        }
                    }

                    background: Item {
                        Rectangle {
                            visible: separator
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: root.helpers ? root.helpers.dp(10) : 10
                            anchors.rightMargin: root.helpers ? root.helpers.dp(10) : 10
                            height: 1
                            color: "#303640"
                        }
                    }

                    onTriggered: {
                        if (modelData.type === "allFilters")
                            root.state.clearFilter()
                        else if (modelData.type === "shortcut")
                            root.state.selectShortcut(entryItem.key)
                        else if (modelData.type === "filter")
                            root.state.chooseMetadataFilter(entryItem)
                    }
                }
            }
        }

        Menu {
            id: filterValueMenu
            title: root.state.pendingFilterTitle

            Repeater {
                model: root.state.filterOptions

                delegate: MenuItem {
                    text: modelData.title || modelData.tag || modelData.key || ""
                    onTriggered: root.state.selectFilterOption(modelData)
                }
            }
        }
    }

    ToolButton {
        visible: root.state.typeChoices.length > 0
        text: root.state.mediaTypeTitle(root.state.displayType()) + " ▾"
        font.family: "Arial"
        font.pixelSize: root.helpers ? root.helpers.sp(12) : 12
        font.weight: Font.DemiBold
        background: Rectangle { color: "transparent" }
        onClicked: typeMenu.open()

        Menu {
            id: typeMenu

            Repeater {
                model: root.state.typeChoices

                delegate: MenuItem {
                    text: root.state.mediaTypeTitle(modelData)
                    onTriggered: root.state.selectType(modelData.key)
                }
            }
        }
    }

    ToolButton {
        text: "By " + root.state.sortDisplayTitle(root.state.currentSort()) + " " + root.state.sortDirectionIndicator() + " ▾"
        font.family: "Arial"
        font.pixelSize: root.helpers ? root.helpers.sp(12) : 12
        font.weight: Font.DemiBold
        background: Rectangle { color: "transparent" }
        onClicked: sortMenu.open()

        Menu {
            id: sortMenu

            Repeater {
                model: root.state.sortChoices

                delegate: MenuItem {
                    text: (modelData.title || modelData.key || "")
                        + (modelData.key === root.state.selectedSortKey ? " " + root.state.sortDirectionIndicator() : "")
                    onTriggered: root.state.selectSort(modelData.key)
                }
            }
        }
    }

    Text {
        text: root.state.contents.length + " items"
        color: "#7f8fa3"
        font.pixelSize: root.helpers ? root.helpers.sp(13) : 13
    }

    Item { Layout.fillWidth: true }
}
