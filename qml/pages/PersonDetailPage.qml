import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../components"

Item {
    id: root
    objectName: "personDetailPage"

    property var appState
    property var person: ({})
    property var helpers
    property var detail: {
        try {
            var parsed = JSON.parse(appState.personDetailJson)
            if (parsed && (parsed.title || parsed.tag || parsed.thumb || parsed.summary))
                return parsed
        } catch (e) {}
        return root.person || {}
    }
    property var mediaItems: {
        try { return JSON.parse(appState.personMediaJson) } catch (e) { return [] }
    }
    property bool summaryExpanded: false

    signal navigateTo(string view, var key)

    function displayTitle() {
        return detail.title || detail.tag || person.title || "Person"
    }

    function displayRole() {
        var role = detail.profession || detail.Profession || person.role || detail.type || detail.item_subtype || ""
        if (role && role !== "tag") return role
        role = person.item_subtype || ""
        if (role && role !== "tag") return role
        return ""
    }

    function displayThumb() {
        return detail.thumb || person.thumb || ""
    }

    function displaySummary() {
        return detail.summary || detail.Summary || detail.biography || detail.Biography || detail.description || ""
    }

    onDetailChanged: summaryExpanded = false

    function firstValue(names) {
        for (var i = 0; i < names.length; i++) {
            var value = detail[names[i]]
            if (value !== undefined && value !== null && value !== "")
                return value
        }
        return ""
    }

    function tagList(items) {
        if (!items || !items.length)
            return ""
        var values = []
        for (var i = 0; i < items.length; i++) {
            var item = items[i]
            var value = item.tag || item.title || item.name || ""
            if (value.length > 0)
                values.push(value)
        }
        return values.join(", ")
    }

    function formatDate(value) {
        if (!value)
            return ""
        var text = value.toString()
        if (text.length >= 10 && text.charAt(4) === "-" && text.charAt(7) === "-")
            return Qt.formatDate(new Date(text), "MMMM d, yyyy")
        return text
    }

    function factRows() {
        var rows = []
        var born = firstValue(["born", "bornAt", "birthDate", "birthdate", "dateOfBirth", "birthday"])
        var died = firstValue(["died", "diedAt", "deathDate", "deathdate", "dateOfDeath", "deathday"])
        var birthplace = firstValue(["birthplace", "birthPlace", "placeOfBirth", "place_of_birth"])
        var country = tagList(detail.Country) || firstValue(["country", "Country"])
        var genres = tagList(detail.Genre)
        var styles = tagList(detail.Style) || tagList(detail.Mood) || firstValue(["style", "Style", "known_for_department"])

        if (born) rows.push({ label: "Born", value: formatDate(born) })
        if (died) rows.push({ label: "Died", value: formatDate(died) })
        if (birthplace) rows.push({ label: "Birthplace", value: birthplace })
        if (country) rows.push({ label: "Country", value: country })
        if (genres) rows.push({ label: "Genre", value: genres })
        if (styles) rows.push({ label: "Style", value: styles })
        return rows
    }

    function initials(name) {
        var trimmed = (name || "").trim()
        if (trimmed.length === 0)
            return "?"
        var parts = trimmed.split(/\s+/)
        if (parts.length >= 2)
            return (parts[0].charAt(0) + parts[parts.length - 1].charAt(0)).toUpperCase()
        return trimmed.substring(0, Math.min(2, trimmed.length)).toUpperCase()
    }

    function mediaTitle() {
        if (person.item_subtype === "artist" || detail.item_subtype === "artist")
            return mediaItems.length + " Items"
        return "Movies & Shows in Media Libraries"
    }

    function isArtistDetail() {
        return person.item_subtype === "artist" || detail.item_subtype === "artist" || detail.media_type === "artist"
    }

    function itemSubtype(item) {
        return item ? (item.item_subtype || item.media_type || item.type || "").toString().toLowerCase() : ""
    }

    function artistTracks() {
        var result = []
        for (var i = 0; i < mediaItems.length; i++) {
            var item = mediaItems[i]
            if ((item.item_kind || "").toString().toLowerCase() === "playable" && itemSubtype(item) === "track")
                result.push(item)
        }
        return result
    }

    function artistReleases() {
        var result = []
        for (var i = 0; i < mediaItems.length; i++) {
            var item = mediaItems[i]
            if ((item.item_kind || "").toString().toLowerCase() === "collection" && itemSubtype(item) === "album")
                result.push(item)
        }
        return result
    }

    function releaseKind(item) {
        var values = [
            item ? item.subtype : "",
            item ? item.subType : "",
            item ? item.secondaryType : "",
            item ? item.albumType : "",
            item ? item.format : ""
        ].join(" ").toLowerCase()
        if (values.indexOf("compilation") >= 0)
            return "compilations"
        if (values.indexOf("single") >= 0 || values.indexOf("ep") >= 0)
            return "singles"
        return "albums"
    }

    function releasesForKind(kind) {
        var result = []
        var releases = artistReleases()
        for (var i = 0; i < releases.length; i++) {
            if (releaseKind(releases[i]) === kind)
                result.push(releases[i])
        }
        return result
    }

    function artistReleaseSections() {
        var sections = []
        var albums = releasesForKind("albums")
        var singles = releasesForKind("singles")
        var compilations = releasesForKind("compilations")
        if (albums.length > 0)
            sections.push({ title: albums.length + " Albums", items: albums })
        if (singles.length > 0)
            sections.push({ title: "Singles & EPs", items: singles })
        if (compilations.length > 0)
            sections.push({ title: "Compilations", items: compilations })
        return sections
    }

    function scrollByPage(direction) {
        pageFlick.scrollByPage(direction)
    }

    Component.onCompleted: {
        if (appState)
            appState.showPersonDetail(person)
    }

    Flickable {
        id: pageFlick
        anchors.fill: parent
        contentWidth: width
        contentHeight: pageColumn.implicitHeight + 48
        clip: true
        focus: true
        activeFocusOnTab: true
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        function scrollByPage(direction) {
            var maxY = Math.max(0, contentHeight - height)
            contentY = Math.max(0, Math.min(maxY, contentY + direction * height * 0.85))
        }

        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_PageDown) {
                scrollByPage(1)
                event.accepted = true
            } else if (event.key === Qt.Key_PageUp) {
                scrollByPage(-1)
                event.accepted = true
            }
        }

        ColumnLayout {
            id: pageColumn
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 28
            spacing: 28

            RowLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignTop
                spacing: 28

                Rectangle {
                    Layout.preferredWidth: root.helpers ? root.helpers.dp(180) : 180
                    Layout.preferredHeight: root.helpers ? root.helpers.dp(260) : 260
                    Layout.alignment: Qt.AlignTop
                    radius: root.helpers ? root.helpers.dp(8) : 8
                    color: "#1a2331"
                    border.color: "#2a3545"
                    border.width: 1
                    clip: true

                    Image {
                        anchors.fill: parent
                        source: root.displayThumb() && root.helpers ? root.helpers.plexImageUrl(root.displayThumb(), 360, 520) : ""
                        fillMode: Image.PreserveAspectCrop
                        visible: source != ""
                    }

                    Text {
                        anchors.centerIn: parent
                        text: root.initials(root.displayTitle())
                        color: "#5a6b7f"
                        font.pixelSize: root.helpers ? root.helpers.sp(48) : 48
                        font.weight: Font.DemiBold
                        visible: root.displayThumb().length === 0
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    spacing: 14

                    Text {
                        text: root.displayTitle()
                        color: "#eef2f7"
                        font.pixelSize: root.helpers ? root.helpers.sp(30) : 30
                        font.weight: Font.DemiBold
                    }

                    Text {
                        text: root.displayRole()
                        color: "#b8c4d2"
                        font.pixelSize: root.helpers ? root.helpers.sp(16) : 16
                        visible: text.length > 0
                    }

                    ColumnLayout {
                        visible: root.factRows().length > 0
                        Layout.fillWidth: true
                        spacing: root.helpers ? root.helpers.dp(8) : 8
                        Repeater {
                            model: root.factRows()
                            delegate: RowLayout {
                                Layout.fillWidth: true
                                spacing: root.helpers ? root.helpers.dp(16) : 16

                                Text {
                                    Layout.preferredWidth: root.helpers ? root.helpers.dp(92) : 92
                                    text: modelData.label
                                    color: "#7f8fa3"
                                    font.pixelSize: root.helpers ? root.helpers.sp(12) : 12
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.value
                                    color: "#cbd4df"
                                    font.pixelSize: root.helpers ? root.helpers.sp(12) : 12
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }

                    ColumnLayout {
                        visible: root.displaySummary().length > 0
                        Layout.preferredWidth: root.helpers ? root.helpers.dp(620) : 620
                        Layout.maximumWidth: root.width - (root.helpers ? root.helpers.dp(280) : 280)
                        spacing: root.helpers ? root.helpers.dp(4) : 4

                        Text {
                            id: summaryText
                            Layout.fillWidth: true
                            Layout.maximumHeight: root.summaryExpanded ? implicitHeight : (root.helpers ? root.helpers.dp(112) : 112)
                            text: root.displaySummary()
                            color: "#d4dbe5"
                            font.pixelSize: root.helpers ? root.helpers.sp(14) : 14
                            lineHeight: 1.35
                            wrapMode: Text.WordWrap
                            clip: !root.summaryExpanded
                        }

                        Text {
                            visible: !root.summaryExpanded && summaryText.implicitHeight > summaryText.height + 1
                            text: "More >"
                            color: "#f1b66a"
                            font.pixelSize: root.helpers ? root.helpers.sp(13) : 13
                            font.weight: Font.DemiBold
                            HoverHandler { id: moreHover; cursorShape: Qt.PointingHandCursor }
                            font.underline: moreHover.hovered
                            TapHandler { onTapped: root.summaryExpanded = true }
                        }

                        Text {
                            visible: root.summaryExpanded && summaryText.implicitHeight > (root.helpers ? root.helpers.dp(112) : 112)
                            text: "Less <"
                            color: "#f1b66a"
                            font.pixelSize: root.helpers ? root.helpers.sp(13) : 13
                            font.weight: Font.DemiBold
                            HoverHandler { id: lessHover; cursorShape: Qt.PointingHandCursor }
                            font.underline: lessHover.hovered
                            TapHandler { onTapped: root.summaryExpanded = false }
                        }
                    }
                }
            }

            ColumnLayout {
                visible: root.mediaItems.length > 0 && !root.isArtistDetail()
                Layout.fillWidth: true
                spacing: 14

                Text {
                    text: root.mediaTitle()
                    color: "#eef2f7"
                    font.pixelSize: root.helpers ? root.helpers.sp(22) : 22
                    font.weight: Font.DemiBold
                }

                Flickable {
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.helpers ? root.helpers.dp(265) : 265
                    contentWidth: mediaRow.implicitWidth
                    contentHeight: root.helpers ? root.helpers.dp(265) : 265
                    clip: true
                    Row {
                        id: mediaRow
                        spacing: 16
                        Repeater {
                            model: root.mediaItems
                            delegate: PosterCard {
                                itemData: modelData
                                helpers: root.helpers
                                onActivated: function(key) { root.navigateTo("itemdetail", key) }
                                onPlayRequested: function(key) { root.appState.preparePlayback(key) }
                            }
                        }
                    }
                }
            }

            Repeater {
                model: root.isArtistDetail() ? root.artistReleaseSections() : []
                delegate: ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 14

                    Text {
                        text: modelData.title
                        color: "#eef2f7"
                        font.pixelSize: root.helpers ? root.helpers.sp(22) : 22
                        font.weight: Font.DemiBold
                    }

                    Flickable {
                        Layout.fillWidth: true
                        Layout.preferredHeight: root.helpers ? root.helpers.dp(255) : 255
                        contentWidth: releaseRow.implicitWidth
                        contentHeight: root.helpers ? root.helpers.dp(255) : 255
                        clip: true

                        Row {
                            id: releaseRow
                            spacing: 16
                            Repeater {
                                model: modelData.items
                                delegate: PosterCard {
                                    itemData: modelData
                                    helpers: root.helpers
                                    baseCardHeight: 170
                                    onActivated: function(key) { root.navigateTo("itemdetail", key) }
                                    onPlayRequested: function(key) { root.appState.preparePlayback(key) }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
