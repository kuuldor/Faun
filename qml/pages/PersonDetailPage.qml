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
        var category = person.creditCategory || detail.creditCategory || ""
        var credit = person.creditRole || detail.creditRole || ""
        if (category && credit && category !== credit)
            return category + " - " + credit
        if (category)
            return category

        var role = detail.profession || detail.Profession || person.profession || person.role || detail.type || detail.item_subtype || ""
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

    function identityValues() {
        var values = []
        function add(value) {
            if (value !== undefined && value !== null && value.toString().length > 0)
                values.push(value.toString())
        }
        add(person.id)
        add(person.tagKey)
        add(person.tag_key)
        add(detail.id)
        add(detail.tagKey)
        add(detail.tag_key)
        return values
    }

    function hasIdentity(value) {
        if (value === undefined || value === null)
            return false
        var text = value.toString()
        var ids = identityValues()
        for (var i = 0; i < ids.length; i++) {
            if (ids[i] === text)
                return true
        }
        return false
    }

    function tagMatchesPerson(tag) {
        if (!tag)
            return false
        if (hasIdentity(tag.id) || hasIdentity(tag.tagKey) || hasIdentity(tag.tag_key))
            return true
        var tagName = tag.tag || tag.title || tag.name || ""
        return tagName.length > 0 && tagName === displayTitle()
    }

    function itemMatchesCredit(item, field) {
        var tags = item ? item[field] : null
        if (!tags || !tags.length)
            return false
        for (var i = 0; i < tags.length; i++) {
            if (tagMatchesPerson(tags[i]))
                return true
        }
        return false
    }

    function addUnique(section, seen, item) {
        var key = (item.rating_key || item.ratingKey || item.key || item.title || "").toString()
        if (key.length === 0)
            key = section.items.length.toString()
        if (seen[key])
            return
        seen[key] = true
        section.items.push(item)
    }

    function fallbackCreditTitle() {
        var role = displayRole().toLowerCase()
        if (role.indexOf("director") >= 0)
            return "As Director"
        if (role.indexOf("writer") >= 0)
            return "As Writer"
        if (role.indexOf("producer") >= 0)
            return "As Producer"
        if (role.indexOf("actor") >= 0 || role.indexOf("role") >= 0)
            return "As Actor"
        return "Credits"
    }

    function creditSections() {
        if (mediaItems.length === 0)
            return []

        var definitions = [
            { title: "As Actor", field: "Role" },
            { title: "As Director", field: "Director" },
            { title: "As Writer", field: "Writer" },
            { title: "As Producer", field: "Producer" }
        ]
        var sections = []
        var matchedAny = false

        for (var d = 0; d < definitions.length; d++) {
            var section = { title: definitions[d].title, items: [] }
            var seen = {}
            for (var i = 0; i < mediaItems.length; i++) {
                if (itemMatchesCredit(mediaItems[i], definitions[d].field)) {
                    addUnique(section, seen, mediaItems[i])
                    matchedAny = true
                }
            }
            if (section.items.length > 0)
                sections.push(section)
        }

        if (!matchedAny)
            sections.push({ title: fallbackCreditTitle(), items: mediaItems })
        return sections
    }

    function creditStats() {
        var sections = creditSections()
        var values = []
        if (mediaItems.length > 0)
            values.push({ label: mediaItems.length + (mediaItems.length === 1 ? " title" : " titles") })
        for (var i = 0; i < sections.length; i++) {
            if (sections[i].items.length > 0)
                values.push({ label: sections[i].title.replace("As ", "") + ": " + sections[i].items.length })
        }
        return values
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

                    Flow {
                        visible: root.creditStats().length > 0
                        Layout.fillWidth: true
                        spacing: root.helpers ? root.helpers.dp(8) : 8

                        Repeater {
                            model: root.creditStats()
                            delegate: Rectangle {
                                height: root.helpers ? root.helpers.dp(26) : 26
                                radius: root.helpers ? root.helpers.dp(6) : 6
                                color: "#172233"
                                border.color: "#2a3545"
                                border.width: 1
                                implicitWidth: chipText.implicitWidth + (root.helpers ? root.helpers.dp(18) : 18)

                                Text {
                                    id: chipText
                                    anchors.centerIn: parent
                                    text: modelData.label
                                    color: "#9fb0c2"
                                    font.pixelSize: root.helpers ? root.helpers.sp(11) : 11
                                    font.weight: Font.DemiBold
                                }
                            }
                        }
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

            Repeater {
                model: !root.isArtistDetail() ? root.creditSections() : []
                delegate: MediaRail {
                    title: modelData.title
                    items: modelData.items
                    helpers: root.helpers
                    showParentTitle: true
                    onActivated: function(key, item) { root.navigateTo("itemdetail", key) }
                    onPlayRequested: function(key, item) { root.appState.preparePlayback(key) }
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
