import QtQuick
import QtQuick.Layouts

Item {
    id: root
    objectName: "detailRouterPage"

    property var appState
    property var helpers
    property string ratingKey: ""
    property var sourceItem: ({})
    property var detail: {
        try { return JSON.parse(appState.itemDetailJson) } catch (e) { return null }
    }

    signal routeResolved(string itemKind, string itemSubtype, var key)

    Component.onCompleted: {
        if (ratingKey)
            appState.showItemDetail(ratingKey)
    }

    onRatingKeyChanged: {
        if (ratingKey)
            appState.showItemDetail(ratingKey)
    }

    onDetailChanged: {
        if (detail && detail.rating_key && detail.rating_key.toString() === ratingKey.toString())
            routeResolved(detail.item_kind || "unknown", detail.item_subtype || detail.media_type || "unknown", detail.rating_key)
    }

    ColumnLayout {
        anchors.centerIn: parent
        spacing: 12
        Text {
            text: "Loading..."
            color: "#dbe3ed"
            font.pixelSize: root.helpers ? root.helpers.sp(18) : 18
            horizontalAlignment: Text.AlignHCenter
        }
        Text {
            text: root.ratingKey
            color: "#5a6b7f"
            font.pixelSize: root.helpers ? root.helpers.sp(12) : 12
            horizontalAlignment: Text.AlignHCenter
            visible: root.ratingKey.length > 0
        }
    }
}
