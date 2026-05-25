import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root

    property var appState
    property var helpers
    property var extras: {
        try { return appState ? JSON.parse(appState.itemExtrasJson) : [] } catch (e) { return [] }
    }
    property var relatedHubs: {
        try { return appState ? JSON.parse(appState.itemRelatedHubsJson) : [] } catch (e) { return [] }
    }

    signal activated(var key, var item)
    signal playRequested(var key, var item)

    Layout.fillWidth: true
    spacing: 24

    function itemSubtype(item) {
        return item ? (item.subtype || item.item_subtype || item.media_type || item.type || "").toString().toLowerCase() : ""
    }

    function isTrailer(item) {
        return itemSubtype(item) === "trailer"
    }

    function filteredExtras(trailers) {
        var result = []
        for (var i = 0; i < extras.length; i++) {
            if (isTrailer(extras[i]) === trailers)
                result.push(extras[i])
        }
        return result
    }

    MediaRail {
        title: "Trailers"
        items: root.filteredExtras(true)
        helpers: root.helpers
        baseCardHeight: 150
        railHeight: 215
        showParentTitle: false
        onActivated: function(key, item) { root.activated(key, item) }
        onPlayRequested: function(key, item) { root.playRequested(key, item) }
    }

    MediaRail {
        title: "Extras"
        items: root.filteredExtras(false)
        helpers: root.helpers
        baseCardHeight: 150
        railHeight: 215
        showParentTitle: false
        onActivated: function(key, item) { root.activated(key, item) }
        onPlayRequested: function(key, item) { root.playRequested(key, item) }
    }

    Repeater {
        model: root.relatedHubs

        delegate: MediaRail {
            title: modelData.title || "Related"
            items: modelData.items || []
            helpers: root.helpers
            showParentTitle: true
            onActivated: function(key, item) { root.activated(key, item) }
            onPlayRequested: function(key, item) { root.playRequested(key, item) }
        }
    }
}
