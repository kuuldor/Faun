import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../components/section"

Item {
    id: root
    objectName: "sectionDetailPage"

    property var appState
    property var helpers
    property string sectionKey: ""
    property int initialActiveTabIndex: 0
    property alias activeTab: sectionState.activeTab
    property alias activeTabIndex: sectionState.activeTabIndex

    signal navigateTo(string view, var key)

    SectionState {
        id: sectionState
        appState: root.appState
        helpers: root.helpers
        sectionKey: root.sectionKey
        initialActiveTabIndex: root.initialActiveTabIndex
        onNavigateTo: function(view, key) { root.navigateTo(view, key) }
    }

    function scrollByPage(direction) {
        if (sectionState.activeTab === "library" || sectionState.activeTab === "playlists")
            libraryGrid.scrollByPage(direction)
        else
            pageFlick.scrollByPage(direction)
    }

    function handleBack() {
        if (sectionState.canNavigateFolderUp()) {
            sectionState.navigateFolderUp()
            return true
        }
        return false
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 12

        SectionHeader {
            helpers: root.helpers
            title: sectionState.sectionTitle
            serverName: root.appState.serverName || ""
            activeTab: sectionState.activeTab
            tabs: sectionState.tabs
            onTabSelected: function(tab) {
                sectionState.activeTab = tab
                if (sectionState.activeTab === "library" || sectionState.activeTab === "playlists")
                    sectionState.refreshLibraryContent()
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Flickable {
                id: pageFlick
                anchors.fill: parent
                contentWidth: width
                contentHeight: pageColumn.implicitHeight + 20
                clip: true
                visible: sectionState.activeTab !== "library" && sectionState.activeTab !== "playlists"
                focus: true
                activeFocusOnTab: true
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                function scrollByPage(direction) {
                    var maxY = Math.max(0, contentHeight - height)
                    contentY = Math.max(0, Math.min(maxY, contentY + direction * height * 0.85))
                }

                ColumnLayout {
                    id: pageColumn
                    width: pageFlick.width
                    spacing: 28

                    SectionRecommendedView {
                        visible: sectionState.activeTab === "recommended"
                        helpers: root.helpers
                        hubs: sectionState.visibleHubs
                        onItemActivated: function(item, key, queueItems) { sectionState.activateLibraryItem(item, key, queueItems) }
                        onPlayRequested: function(item, key, queueItems) { sectionState.playLibraryItem(item, key, queueItems) }
                    }

                    SectionCategoriesView {
                        visible: sectionState.activeTab === "categories"
                        helpers: root.helpers
                        state: sectionState
                        categories: sectionState.categories
                        availableWidth: pageFlick.width
                        onCategorySelected: function(category) { sectionState.selectCategory(category) }
                    }
                }
            }

            ColumnLayout {
                anchors.fill: parent
                spacing: 14
                visible: sectionState.activeTab === "library" || sectionState.activeTab === "playlists"

                SectionLibraryToolbar {
                    state: sectionState
                    helpers: root.helpers
                    visible: sectionState.activeTab === "library"
                }

                SectionLibraryGrid {
                    id: libraryGrid
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    state: sectionState
                    helpers: root.helpers
                    onItemActivated: function(item, key) { sectionState.activateLibraryItem(item, key) }
                    onPlayRequested: function(item, key) { sectionState.playLibraryItem(item, key) }
                }
            }
        }
    }
}
