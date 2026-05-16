import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../components"

Item {
    id: root
    objectName: "searchPage"

    property var appState
    property var helpers
    property string searchQuery: ""
    signal navigateTo(string view, var key)

    function scrollByPage(direction) {
        searchFlickable.contentY = Math.max(0, Math.min(
            searchFlickable.contentHeight - searchFlickable.height,
            searchFlickable.contentY + direction * searchFlickable.height * 0.85))
    }

    property var searchResults: {
        try { return JSON.parse(appState.searchResultsJson) } catch (e) { return [] }
    }

    property int totalItemCount: {
        var count = 0
        for (var i = 0; i < searchResults.length; i++)
            count += (searchResults[i].items || []).length
        return count
    }

    function personLabel(hub) {
        if (!hub || !hub.hub_type) return ""
        var personalTypes = ["actor", "director", "artist", "writer", "producer", "composer", "photographer"]
        var t = hub.hub_type.toLowerCase()
        if (personalTypes.indexOf(t) >= 0)
            return t.charAt(0).toUpperCase() + t.slice(1)
        return ""
    }

    Flickable {
        id: searchFlickable
        anchors.fill: parent
        anchors.leftMargin: 24
        anchors.rightMargin: 24
        contentWidth: width - anchors.leftMargin - anchors.rightMargin
        contentHeight: searchColumn.implicitHeight + 24
        clip: true
        focus: true
        activeFocusOnTab: true
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_PageDown) {
                root.scrollByPage(1)
                event.accepted = true
            } else if (event.key === Qt.Key_PageUp) {
                root.scrollByPage(-1)
                event.accepted = true
            }
        }

        ColumnLayout {
            id: searchColumn
            width: parent.width
            spacing: 28

            ColumnLayout {
                Layout.fillWidth: true
                Layout.topMargin: 24
                spacing: 6

                Text {
                    text: root.searchQuery.length > 0 ? "Results for \"" + root.searchQuery + "\"" : "Search"
                    color: "#eef2f7"
                    font.pixelSize: root.helpers ? root.helpers.sp(24) : 24
                    font.weight: Font.DemiBold
                }

                Text {
                    visible: root.searchQuery.length > 0
                    text: root.totalItemCount + " " + (root.totalItemCount === 1 ? "result" : "results")
                    color: "#7f8fa3"
                    font.pixelSize: root.helpers ? root.helpers.sp(14) : 14
                }
            }

            Text {
                visible: root.searchQuery.length > 0 && root.searchResults.length === 0
                Layout.fillWidth: true
                text: "No results found."
                color: "#7f8fa3"
                font.pixelSize: root.helpers ? root.helpers.sp(15) : 15
            }

            Text {
                visible: root.searchQuery.length === 0
                Layout.fillWidth: true
                text: "Type a query and press Enter to search."
                color: "#7f8fa3"
                font.pixelSize: root.helpers ? root.helpers.sp(15) : 15
            }

            Repeater {
                model: root.searchResults

                delegate: ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 14
                    visible: (modelData.items || []).length > 0

                    Text {
                        text: modelData.title || ""
                        color: "#eef2f7"
                        font.pixelSize: root.helpers ? root.helpers.sp(20) : 20
                        font.weight: Font.DemiBold
                    }

                    Flickable {
                        Layout.fillWidth: true
                        Layout.preferredHeight: root.helpers ? root.helpers.dp(260) : 260
                        contentWidth: hubRow.implicitWidth
                        contentHeight: root.helpers ? root.helpers.dp(260) : 260
                        clip: true

                        Row {
                            id: hubRow
                            spacing: 16
                            property var hubData: modelData

                            Repeater {
                                model: hubRow.hubData.items || []

                                delegate: PosterCard {
                                    itemData: modelData
                                    helpers: root.helpers
                                    showParentTitle: true
                                    subtitle: root.personLabel(hubRow.hubData)
                                    onActivated: function(key) { root.navigateTo("itemdetail", key) }
                                    onPlayRequested: function(key) { root.appState.preparePlayback(key) }
                                    onPersonSelected: function(person) { root.navigateTo("persondetail", person) }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
