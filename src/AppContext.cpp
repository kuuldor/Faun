#include "AppContext.h"
#include "Logging.h"
#include <QRegularExpression>
#include <QDebug>
#include <QDateTime>
#include <QSettings>
#include <QString>
#include <QSslError>
#include <QUrlQuery>
#include <QRandomGenerator>
#include <algorithm>
#include <functional>
#include <memory>

namespace {
QString itemRatingKey(const QJsonObject &item) {
    QString key = item["rating_key"].toString();
    if (key.isEmpty() || key == "0")
        key = item["ratingKey"].toString();
    if ((key.isEmpty() || key == "0") && item["key"].isString()) {
        static const QRegularExpression metadataKeyPattern(QStringLiteral("/library/metadata/([0-9]+)"));
        const QRegularExpressionMatch match = metadataKeyPattern.match(item["key"].toString());
        if (match.hasMatch())
            key = match.captured(1);
    }
    return key == "0" ? QString() : key;
}

QString itemSubtype(const QJsonObject &item) {
    const QString subtype = item["item_subtype"].toString();
    if (!subtype.isEmpty())
        return subtype.toLower();
    const QString mediaType = item["media_type"].toString();
    return (mediaType.isEmpty() ? item["type"].toString() : mediaType).toLower();
}

QJsonObject normalizeQueueItem(QJsonObject item) {
    const QString ratingKey = itemRatingKey(item);
    if (!ratingKey.isEmpty())
        item["rating_key"] = ratingKey;
    if (item["item_subtype"].toString().isEmpty()) {
        const QString subtype = itemSubtype(item);
        if (!subtype.isEmpty())
            item["item_subtype"] = subtype;
    }
    if (item["item_kind"].toString().isEmpty() && itemSubtype(item) == "photo")
        item["item_kind"] = QStringLiteral("photo");
    if (item["parent_rating_key"].toString().isEmpty() && !item["parentRatingKey"].toString().isEmpty())
        item["parent_rating_key"] = item["parentRatingKey"].toString();
    return item;
}

QString jsonIdString(const QJsonValue &value) {
    if (value.isString())
        return value.toString();
    if (value.isDouble())
        return QString::number(value.toInt());
    return {};
}

QString sanitizedUrl(QUrl url) {
    QUrlQuery query(url);
    if (query.hasQueryItem(QStringLiteral("X-Plex-Token")))
        query.removeAllQueryItems(QStringLiteral("X-Plex-Token"));
    url.setQuery(query);
    return url.toString(QUrl::RemoveUserInfo);
}

QString selectedStreamId(const QJsonObject &item, int streamType, const QString &fallback = {}) {
    const QJsonArray media = item["Media"].toArray();
    if (media.isEmpty()) {
        qCDebug(faunPlaybackLog) << "Plex stream selection metadata missing media"
                 << "type" << streamType
                 << "fallback" << fallback;
        return fallback;
    }

    const QJsonArray parts = media.first().toObject()["Part"].toArray();
    if (parts.isEmpty()) {
        qCDebug(faunPlaybackLog) << "Plex stream selection metadata missing parts"
                 << "type" << streamType
                 << "fallback" << fallback;
        return fallback;
    }

    const QJsonArray streams = parts.first().toObject()["Stream"].toArray();
    QString firstId;
    for (const auto &value : streams) {
        const QJsonObject stream = value.toObject();
        if (stream["streamType"].toInt() != streamType)
            continue;
        const QString id = jsonIdString(stream["id"]);
        if (firstId.isEmpty())
            firstId = id;
        qCDebug(faunPlaybackLog) << "Plex stream candidate"
                 << "type" << streamType
                 << "id" << id
                 << "selected" << stream["selected"].toBool()
                 << "default" << stream["default"].toBool()
                 << "language" << stream["languageCode"].toString(stream["language"].toString())
                 << "codec" << stream["codec"].toString()
                 << "title" << stream["title"].toString();
        if (stream["selected"].toBool()) {
            qCDebug(faunPlaybackLog) << "Plex selected stream id"
                     << "type" << streamType
                     << "id" << id;
            return id;
        }
    }

    const QString selected = firstId.isEmpty() ? fallback : firstId;
    qCDebug(faunPlaybackLog) << "Plex selected stream fallback"
             << "type" << streamType
             << "id" << selected
             << "firstId" << firstId
             << "fallback" << fallback;
    return selected;
}

QString generateTranscodeSessionId() {
    static constexpr char chars[] = "0123456789abcdefghijklmnopqrstuvwxyz";
    QString id;
    id.reserve(26);
    auto *rng = QRandomGenerator::global();
    for (int i = 0; i < 26; ++i)
        id.append(QLatin1Char(chars[rng->bounded(36)]));
    return id;
}

bool isPlayableQueueItem(const QJsonObject &item) {
    const QString kind = item["item_kind"].toString();
    return (kind == "playable" || kind == "photo" || itemSubtype(item) == "photo") && !itemRatingKey(item).isEmpty();
}

bool isPhotoContainerQueueItem(const QJsonObject &item) {
    if (itemSubtype(item) != "photo")
        return false;
    return item["key"].toString().contains(QStringLiteral("/children"));
}

bool isPhotoCollectionQueueItem(const QJsonObject &item) {
    const QString subtype = itemSubtype(item);
    const QString sectionType = item["librarySectionType"].toString().toLower()
        + item["library_section_type"].toString().toLower()
        + item["viewGroup"].toString().toLower()
        + item["view_group"].toString().toLower();
    const QString sectionTitle = item["librarySectionTitle"].toString().toLower()
        + item["library_section_title"].toString().toLower();

    return subtype == "photoalbum"
        || isPhotoContainerQueueItem(item)
        || (subtype == "album" && (sectionType.contains(QStringLiteral("photo")) || sectionTitle.contains(QStringLiteral("photo"))));
}

bool isCollectionQueueItem(const QJsonObject &item) {
    const QString kind = item["item_kind"].toString().toLower();
    const QString subtype = itemSubtype(item);
    return kind == "collection"
        || kind == "playlist"
        || isPhotoCollectionQueueItem(item)
        || subtype == "show"
        || subtype == "season"
        || subtype == "artist"
        || subtype == "album"
        || subtype == "photoalbum"
        || subtype == "playlist"
        || subtype == "collection";
}

QJsonObject normalizeMediaLikeItem(QJsonObject item) {
    item = normalizeQueueItem(item);
    const QString subtype = itemSubtype(item);
    if (item["item_kind"].toString().isEmpty()) {
        if (subtype == "movie" || subtype == "episode" || subtype == "track" || subtype == "clip")
            item["item_kind"] = QStringLiteral("playable");
        else if (subtype == "artist" || subtype == "show" || subtype == "season" || subtype == "album" || subtype == "photoalbum" || subtype == "collection")
            item["item_kind"] = QStringLiteral("collection");
        else if (subtype == "playlist")
            item["item_kind"] = QStringLiteral("playlist");
    }
    if (item["parent_thumb"].toString().isEmpty() && !item["parentThumb"].toString().isEmpty())
        item["parent_thumb"] = item["parentThumb"].toString();
    return item;
}

bool isArtistReleaseItem(const QJsonObject &item) {
    return isCollectionQueueItem(item) && itemSubtype(item) == "album" && !itemRatingKey(item).isEmpty();
}

void appendUniqueMediaItem(QJsonArray *items, QSet<QString> *seenKeys, const QJsonObject &item) {
    const QString key = itemRatingKey(item);
    if (key.isEmpty() || seenKeys->contains(key))
        return;
    seenKeys->insert(key);
    items->append(item);
}

void collectArtistTreeMedia(const QJsonValue &value, QJsonArray *releases, QJsonArray *leaves, QSet<QString> *seenReleaseKeys, QSet<QString> *seenLeafKeys) {
    if (value.isArray()) {
        const QJsonArray array = value.toArray();
        for (const auto &entry : array)
            collectArtistTreeMedia(entry, releases, leaves, seenReleaseKeys, seenLeafKeys);
        return;
    }

    if (!value.isObject())
        return;

    const QJsonObject object = value.toObject();
    QJsonObject item = normalizeMediaLikeItem(object);
    const QString key = itemRatingKey(item);
    const QString subtype = itemSubtype(item);
    if (!key.isEmpty()) {
        if (isPlayableQueueItem(item)) {
            appendUniqueMediaItem(leaves, seenLeafKeys, item);
        } else if (isArtistReleaseItem(item)) {
            appendUniqueMediaItem(releases, seenReleaseKeys, item);
        } else if ((subtype == "single" || subtype == "ep" || subtype == "compilation") && !item["title"].toString().isEmpty()) {
            item["item_kind"] = QStringLiteral("collection");
            item["item_subtype"] = QStringLiteral("album");
            appendUniqueMediaItem(releases, seenReleaseKeys, item);
        }
    }

    for (auto it = object.constBegin(); it != object.constEnd(); ++it)
        collectArtistTreeMedia(it.value(), releases, leaves, seenReleaseKeys, seenLeafKeys);
}

bool currentSectionContentsHaveItems(const QString &json) {
    const auto doc = QJsonDocument::fromJson(json.toUtf8());
    if (doc.isArray())
        return !doc.array().isEmpty();
    if (doc.isObject())
        return !doc.object()["items"].toArray().isEmpty();
    return false;
}

QString sectionContentsPayload(const QString &sectionKey, const QJsonArray &items) {
    QJsonObject payload;
    payload["sectionKey"] = sectionKey;
    payload["items"] = items;
    return QString::fromUtf8(QJsonDocument(payload).toJson(QJsonDocument::Compact));
}

QString sectionObjectPayload(const QString &sectionKey, const QJsonObject &item) {
    QJsonObject payload;
    payload["sectionKey"] = sectionKey;
    payload["item"] = item;
    return QString::fromUtf8(QJsonDocument(payload).toJson(QJsonDocument::Compact));
}

QString sectionArrayPayload(const QString &sectionKey, const QJsonArray &items) {
    QJsonObject payload;
    payload["sectionKey"] = sectionKey;
    payload["items"] = items;
    return QString::fromUtf8(QJsonDocument(payload).toJson(QJsonDocument::Compact));
}

QString serversToJson(const QVector<MediaServer> &servers) {
    QJsonArray arr;
    for (const auto &s : servers)
        arr.append(s.toJson());
    return QString::fromUtf8(QJsonDocument(arr).toJson(QJsonDocument::Compact));
}

QString sectionKeyFromDirectory(const QJsonObject &dir) {
    const QString id = jsonIdString(dir["id"]);
    if (!id.isEmpty())
        return id;

    const QString key = dir["key"].toString();
    static const QRegularExpression sectionPathPattern(QStringLiteral("/library/sections/([^/?]+)"));
    const QRegularExpressionMatch match = sectionPathPattern.match(key);
    if (match.hasMatch())
        return match.captured(1);
    return key;
}

QJsonObject navigationItemFromLibrarySection(const QJsonObject &section) {
    QJsonObject item = section;
    const QString sectionKey = sectionKeyFromDirectory(section);
    item["key"] = sectionKey;
    item["sectionKey"] = sectionKey;
    item["kind"] = QStringLiteral("librarySection");
    if (item["title"].toString().isEmpty())
        item["title"] = QStringLiteral("Library");
    return item;
}

QJsonArray navigationItemsFromSections(const QJsonArray &sections) {
    QJsonArray items;
    for (const auto &value : sections)
        items.append(navigationItemFromLibrarySection(value.toObject()));
    return items;
}

QJsonObject navigationItemFromProviderDirectory(const QJsonObject &provider, const QJsonObject &dir) {
    QJsonObject item = dir;
    item["kind"] = QStringLiteral("providerDirectory");
    item["providerIdentifier"] = provider["identifier"].toString();
    item["providerTitle"] = provider["title"].toString();
    item["providerProtocols"] = provider["protocols"].toString();
    if (item["title"].toString().isEmpty())
        item["title"] = provider["title"].toString(QStringLiteral("Provider"));
    return item;
}

bool isLiveTvProvider(const QJsonObject &provider) {
    const QString protocols = provider["protocols"].toString().toLower();
    const QString identifier = provider["identifier"].toString().toLower();
    const QString title = provider["title"].toString().toLower();
    return protocols.contains(QStringLiteral("livetv"))
        || identifier.startsWith(QStringLiteral("tv.plex.providers.epg"))
        || title.contains(QStringLiteral("live tv"));
}

QJsonObject liveTvNavigationItemFromProvider(const QJsonObject &provider, const QJsonArray &features) {
    QJsonObject fallback;
    QJsonObject preferred;

    for (const auto &featureValue : features) {
        const QJsonObject feature = featureValue.toObject();
        if (feature["type"].toString() != QStringLiteral("content"))
            continue;

        const QJsonArray directories = feature["Directory"].toArray();
        for (const auto &dirValue : directories) {
            const QJsonObject dir = dirValue.toObject();
            if (fallback.isEmpty())
                fallback = dir;

            const QString title = dir["title"].toString().toLower();
            if (dir.contains(QStringLiteral("Pivot")) && (title.contains(QStringLiteral("live tv")) || title.contains(QStringLiteral("dvr"))))
                return navigationItemFromProviderDirectory(provider, dir);

            if (preferred.isEmpty() && dir.contains(QStringLiteral("Pivot")))
                preferred = dir;
        }
    }

    if (!preferred.isEmpty())
        return navigationItemFromProviderDirectory(provider, preferred);
    if (!fallback.isEmpty())
        return navigationItemFromProviderDirectory(provider, fallback);

    QJsonObject item;
    item["kind"] = QStringLiteral("providerDirectory");
    item["providerIdentifier"] = provider["identifier"].toString();
    item["providerTitle"] = provider["title"].toString();
    item["providerProtocols"] = provider["protocols"].toString();
    item["title"] = provider["title"].toString(QStringLiteral("Live TV"));
    return item;
}

QJsonArray navigationItemsFromMediaProviders(const QJsonArray &providers, const QJsonArray &fallbackSections) {
    QJsonArray items;
    QSet<QString> seenLibrarySections;

    for (const auto &providerValue : providers) {
        const QJsonObject provider = providerValue.toObject();
        const QString providerIdentifier = provider["identifier"].toString();
        const bool libraryProvider = providerIdentifier == QStringLiteral("com.plexapp.plugins.library");
        const QJsonArray features = provider["Feature"].toArray();

        if (!libraryProvider && isLiveTvProvider(provider)) {
            items.append(liveTvNavigationItemFromProvider(provider, features));
            continue;
        }

        if (!libraryProvider)
            continue;

        for (const auto &featureValue : features) {
            const QJsonObject feature = featureValue.toObject();
            if (feature["type"].toString() != QStringLiteral("content"))
                continue;

            const QJsonArray directories = feature["Directory"].toArray();
            for (const auto &dirValue : directories) {
                const QJsonObject dir = dirValue.toObject();
                const QString key = dir["key"].toString();
                if (key.startsWith(QStringLiteral("/library/sections/"))) {
                    const QString sectionKey = sectionKeyFromDirectory(dir);
                    if (!sectionKey.isEmpty() && !seenLibrarySections.contains(sectionKey)) {
                        seenLibrarySections.insert(sectionKey);
                        items.append(navigationItemFromLibrarySection(dir));
                    }
                }
            }
        }
    }

    if (items.isEmpty())
        return navigationItemsFromSections(fallbackSections);

    for (const auto &sectionValue : fallbackSections) {
        const QJsonObject section = sectionValue.toObject();
        const QString sectionKey = sectionKeyFromDirectory(section);
        if (!sectionKey.isEmpty() && !seenLibrarySections.contains(sectionKey))
            items.append(navigationItemFromLibrarySection(section));
    }

    return items;
}

QString liveTvDvrIdFromProviderIdentifier(const QString &providerIdentifier) {
    const int colon = providerIdentifier.lastIndexOf(':');
    if (colon >= 0 && colon + 1 < providerIdentifier.size())
        return providerIdentifier.mid(colon + 1);
    return {};
}

QString liveTvChannelIdentifier(const QJsonObject &channel) {
    qWarning().noquote() << "LIVE_TV_CHANNEL_IDENTIFIER_INPUT" << QString::fromUtf8(QJsonDocument(channel).toJson(QJsonDocument::Compact));
    const auto firstValue = [](const QJsonObject &object, const QStringList &keys) {
        for (const auto &key : keys) {
            const QString value = jsonIdString(object[key]);
            if (!value.isEmpty())
                return value;
        }
        return QString{};
    };

    const QString direct = firstValue(channel, {
        QStringLiteral("gridKey"),
        QStringLiteral("channelIdentifier"),
        QStringLiteral("channel"),
        QStringLiteral("identifier"),
        QStringLiteral("channelId"),
        QStringLiteral("channelID")
    });
    if (!direct.isEmpty())
        return direct;

    const auto channelObjectValue = [&firstValue](const QJsonObject &object) {
        const QString id = firstValue(object, {
            QStringLiteral("id"),
            QStringLiteral("gridKey"),
            QStringLiteral("channelIdentifier"),
            QStringLiteral("channel"),
            QStringLiteral("identifier")
        });
        if (!id.isEmpty())
            return id;
        return firstValue(object, {
            QStringLiteral("vcn"),
            QStringLiteral("number"),
            QStringLiteral("channelNumber")
        });
    };

    const QJsonValue channelValue = channel[QStringLiteral("Channel")];
    if (channelValue.isObject()) {
        const QString value = channelObjectValue(channelValue.toObject());
        if (!value.isEmpty())
            return value;
    } else if (channelValue.isArray()) {
        for (const auto &value : channelValue.toArray()) {
            const QString id = channelObjectValue(value.toObject());
            if (!id.isEmpty())
                return id;
        }
    }

    const QJsonArray media = channel["Media"].toArray();
    for (const auto &mediaValue : media) {
        const QJsonObject mediaObject = mediaValue.toObject();
        const QString value = firstValue(mediaObject, {
            QStringLiteral("channelIdentifier"),
            QStringLiteral("channel"),
            QStringLiteral("channelId"),
            QStringLiteral("channelID"),
            QStringLiteral("channelNumber")
        });
        if (!value.isEmpty())
            return value;
    }

    if (!jsonIdString(channel[QStringLiteral("vcn")]).isEmpty()
        || !jsonIdString(channel[QStringLiteral("callSign")]).isEmpty()) {
        const QString channelRowId = firstValue(channel, {
            QStringLiteral("id"),
            QStringLiteral("gridKey"),
            QStringLiteral("channelIdentifier"),
            QStringLiteral("channel"),
            QStringLiteral("identifier"),
            QStringLiteral("vcn"),
            QStringLiteral("number"),
            QStringLiteral("channelNumber")
        });
        if (!channelRowId.isEmpty())
            return channelRowId;
    }

    const QString fallback = firstValue(channel, {
        QStringLiteral("vcn"),
        QStringLiteral("number"),
        QStringLiteral("channelNumber")
    });
    return fallback;
}

QString firstPartKey(const QJsonObject &item) {
    const QJsonArray media = item["Media"].toArray();
    for (const auto &mediaValue : media) {
        const QJsonArray parts = mediaValue.toObject()["Part"].toArray();
        for (const auto &partValue : parts) {
            const QString key = partValue.toObject()["key"].toString();
            if (!key.isEmpty())
                return key;
        }
    }
    return {};
}

QString liveTvSessionIdentifierFromPartKey(const QString &partKey) {
    static const QRegularExpression pattern(QStringLiteral("/livetv/sessions/[^/]+/([^/?]+)/"));
    const QRegularExpressionMatch match = pattern.match(partKey);
    if (match.hasMatch())
        return match.captured(1);
    return {};
}

QString liveTvSessionPathFromPartKey(const QString &partKey) {
    static const QRegularExpression pattern(QStringLiteral("(/livetv/sessions/[^/?]+)"));
    const QRegularExpressionMatch match = pattern.match(partKey);
    if (match.hasMatch())
        return match.captured(1);
    return {};
}

QString liveTvProgramChannelKey(const QJsonObject &program) {
    const QJsonArray media = program[QStringLiteral("Media")].toArray();
    for (const auto &mediaValue : media) {
        const QJsonObject media = mediaValue.toObject();
        const QString id = jsonIdString(media[QStringLiteral("channelIdentifier")]);
        if (!id.isEmpty())
            return id;
        const QString gridKey = jsonIdString(media[QStringLiteral("gridKey")]);
        if (!gridKey.isEmpty())
            return gridKey;
        const QString channelId = jsonIdString(media[QStringLiteral("channelID")]);
        if (!channelId.isEmpty())
            return channelId;
    }
    const QString channelIdentifier = jsonIdString(program[QStringLiteral("channelIdentifier")]);
    if (!channelIdentifier.isEmpty())
        return channelIdentifier;
    return jsonIdString(program[QStringLiteral("gridKey")]);
}

void appendUniqueString(QStringList *values, const QString &value) {
    if (!value.isEmpty() && !values->contains(value))
        values->append(value);
}

QStringList liveTvChannelAliases(const QJsonObject &channel) {
    QStringList aliases;
    const QStringList directKeys = {
        QStringLiteral("id"),
        QStringLiteral("gridKey"),
        QStringLiteral("channelIdentifier"),
        QStringLiteral("channelKey"),
        QStringLiteral("channelId"),
        QStringLiteral("channelID"),
        QStringLiteral("identifier"),
        QStringLiteral("lineupIdentifier"),
        QStringLiteral("deviceIdentifier"),
        QStringLiteral("vcn"),
        QStringLiteral("number"),
        QStringLiteral("channelNumber"),
        QStringLiteral("callSign")
    };
    for (const auto &key : directKeys)
        appendUniqueString(&aliases, jsonIdString(channel[key]));

    const QJsonArray media = channel[QStringLiteral("Media")].toArray();
    for (const auto &mediaValue : media) {
        const QJsonObject mediaObject = mediaValue.toObject();
        const QStringList mediaKeys = {
            QStringLiteral("channelIdentifier"),
            QStringLiteral("gridKey"),
            QStringLiteral("channelID"),
            QStringLiteral("channelId"),
            QStringLiteral("channelVcn"),
            QStringLiteral("channelCallSign")
        };
        for (const auto &key : mediaKeys)
            appendUniqueString(&aliases, jsonIdString(mediaObject[key]));
    }
    return aliases;
}

QStringList liveTvProgramChannelAliases(const QJsonObject &program) {
    QStringList aliases = liveTvChannelAliases(program);
    appendUniqueString(&aliases, liveTvProgramChannelKey(program));
    const QJsonArray media = program[QStringLiteral("Media")].toArray();
    for (const auto &mediaValue : media) {
        const QJsonObject mediaObject = mediaValue.toObject();
        appendUniqueString(&aliases, jsonIdString(mediaObject[QStringLiteral("channelIdentifier")]));
        appendUniqueString(&aliases, jsonIdString(mediaObject[QStringLiteral("gridKey")]));
        appendUniqueString(&aliases, jsonIdString(mediaObject[QStringLiteral("channelID")]));
        appendUniqueString(&aliases, jsonIdString(mediaObject[QStringLiteral("channelVcn")]));
        appendUniqueString(&aliases, jsonIdString(mediaObject[QStringLiteral("channelCallSign")]));
    }
    return aliases;
}

qint64 liveTvProgramTime(const QJsonObject &program, const QString &key) {
    const QJsonValue topValue = program[key];
    if (!topValue.isUndefined())
        return static_cast<qint64>(topValue.toDouble());
    const QJsonArray media = program[QStringLiteral("Media")].toArray();
    for (const auto &mediaValue : media) {
        const QJsonValue mediaTime = mediaValue.toObject()[key];
        if (!mediaTime.isUndefined())
            return static_cast<qint64>(mediaTime.toDouble());
    }
    return 0;
}

QJsonObject liveTvChannelFromProgram(const QJsonObject &program, const QString &channelKey) {
    QJsonObject channel;
    const QJsonArray mediaArray = program[QStringLiteral("Media")].toArray();
    const QJsonObject media = mediaArray.isEmpty() ? QJsonObject{} : mediaArray.first().toObject();
    channel[QStringLiteral("id")] = channelKey;
    channel[QStringLiteral("gridKey")] = channelKey;
    channel[QStringLiteral("channelIdentifier")] = jsonIdString(media[QStringLiteral("channelIdentifier")]);
    if (channel[QStringLiteral("channelIdentifier")].toString().isEmpty())
        channel[QStringLiteral("channelIdentifier")] = jsonIdString(program[QStringLiteral("channelIdentifier")]);
    if (channel[QStringLiteral("channelIdentifier")].toString().isEmpty())
        channel[QStringLiteral("channelIdentifier")] = jsonIdString(program[QStringLiteral("gridKey")]);
    if (channel[QStringLiteral("channelIdentifier")].toString().isEmpty())
        channel[QStringLiteral("channelIdentifier")] = channelKey;
    channel[QStringLiteral("vcn")] = jsonIdString(media[QStringLiteral("channelVcn")]);
    if (channel[QStringLiteral("vcn")].toString().isEmpty())
        channel[QStringLiteral("vcn")] = jsonIdString(program[QStringLiteral("vcn")]);
    channel[QStringLiteral("callSign")] = media[QStringLiteral("channelCallSign")].toString(program[QStringLiteral("callSign")].toString());
    channel[QStringLiteral("title")] = media[QStringLiteral("channelTitle")].toString(program[QStringLiteral("title")].toString());
    channel[QStringLiteral("thumb")] = media[QStringLiteral("channelThumb")].toString(program[QStringLiteral("thumb")].toString());
    if (channel[QStringLiteral("title")].toString().isEmpty())
        channel[QStringLiteral("title")] = channel[QStringLiteral("callSign")].toString(channelKey);
    return channel;
}

QJsonObject liveTvChannelFromChannel(QJsonObject channel) {
    const QStringList aliases = liveTvChannelAliases(channel);
    const QString channelKey = aliases.isEmpty() ? QString{} : aliases.first();
    if (channel[QStringLiteral("id")].toString().isEmpty())
        channel[QStringLiteral("id")] = channelKey;
    if (channel[QStringLiteral("gridKey")].toString().isEmpty())
        channel[QStringLiteral("gridKey")] = channelKey;
    if (channel[QStringLiteral("channelIdentifier")].toString().isEmpty())
        channel[QStringLiteral("channelIdentifier")] = channelKey;
    if (channel[QStringLiteral("title")].toString().isEmpty())
        channel[QStringLiteral("title")] = channel[QStringLiteral("callSign")].toString(channelKey);
    return channel;
}

void appendLiveTvProgramToRow(QJsonObject *row, QJsonObject program) {
    const qint64 beginsAt = liveTvProgramTime(program, QStringLiteral("beginsAt"));
    const qint64 endsAt = liveTvProgramTime(program, QStringLiteral("endsAt"));
    if (beginsAt <= 0 || endsAt <= beginsAt)
        return;
    program[QStringLiteral("beginsAt")] = beginsAt;
    program[QStringLiteral("endsAt")] = endsAt;
    QJsonArray rowPrograms = (*row)[QStringLiteral("programs")].toArray();
    rowPrograms.append(program);
    (*row)[QStringLiteral("programs")] = rowPrograms;
}

int liveTvGuideRowIndex(const QList<QStringList> &rowAliases, const QStringList &aliases) {
    for (const auto &alias : aliases) {
        for (int i = 0; i < rowAliases.size(); ++i) {
            if (rowAliases[i].contains(alias))
                return i;
        }
    }
    return -1;
}

QJsonArray liveTvGuideRowsFromPrograms(const QJsonArray &programs, const QJsonArray &channels = {}) {
    QList<QJsonObject> rows;
    QList<QStringList> rowAliases;
    for (const auto &channelValue : channels) {
        QJsonObject channel = liveTvChannelFromChannel(channelValue.toObject());
        const QStringList aliases = liveTvChannelAliases(channel);
        if (aliases.isEmpty())
            continue;
        if (liveTvGuideRowIndex(rowAliases, aliases) >= 0)
            continue;
        QJsonObject row;
        row[QStringLiteral("channelKey")] = aliases.first();
        row[QStringLiteral("channel")] = channel;
        row[QStringLiteral("programs")] = QJsonArray{};
        rows.append(row);
        rowAliases.append(aliases);
    }

    for (const auto &programValue : programs) {
        QJsonObject program = programValue.toObject();
        const QStringList aliases = liveTvProgramChannelAliases(program);
        if (aliases.isEmpty())
            continue;

        int idx = liveTvGuideRowIndex(rowAliases, aliases);
        if (idx < 0) {
            idx = rows.size();
            const QString channelKey = aliases.first();
            QJsonObject row;
            row[QStringLiteral("channelKey")] = channelKey;
            row[QStringLiteral("channel")] = liveTvChannelFromProgram(program, channelKey);
            row[QStringLiteral("programs")] = QJsonArray{};
            rows.append(row);
            rowAliases.append(aliases);
        }

        appendLiveTvProgramToRow(&rows[idx], program);
        const QStringList nestedKeys = {
            QStringLiteral("Guide"),
            QStringLiteral("Metadata"),
            QStringLiteral("Video")
        };
        for (const auto &key : nestedKeys) {
            const QJsonArray nestedPrograms = program[key].toArray();
            for (const auto &nestedValue : nestedPrograms) {
                QJsonObject nested = nestedValue.toObject();
                if (!nested.contains(QStringLiteral("Media")) && program.contains(QStringLiteral("Media")))
                    nested[QStringLiteral("Media")] = program[QStringLiteral("Media")];
                appendLiveTvProgramToRow(&rows[idx], nested);
            }
        }
    }

    std::sort(rows.begin(), rows.end(), [](const QJsonObject &a, const QJsonObject &b) {
        const QJsonObject ca = a[QStringLiteral("channel")].toObject();
        const QJsonObject cb = b[QStringLiteral("channel")].toObject();
        const QString va = ca[QStringLiteral("vcn")].toString();
        const QString vb = cb[QStringLiteral("vcn")].toString();
        if (va.isEmpty() || vb.isEmpty())
            return va < vb;
        bool aok = false, bok = false;
        double da = va.toDouble(&aok);
        double db = vb.toDouble(&bok);
        if (aok && bok) return da < db;
        return va < vb;
    });

    QJsonArray result;
    for (const auto &row : rows)
        result.append(row);
    return result;
}

QString manualServerDisplayName(const QString &serverUrl) {
    const QUrl url(serverUrl);
    if (!url.host().isEmpty())
        return url.host();
    return serverUrl;
}

}

AppContext::AppContext(QObject *parent)
    : QObject(parent)
    , m_nam(new QNetworkAccessManager(this))
    , m_client(new PlexClient(this))
{
    QSettings s;
    m_authToken = s.value("auth/token").toString();
    m_serverUrl = s.value("auth/serverUrl").toString();
    m_serverName = s.value("auth/serverName").toString();
    m_manualServerUrl = s.value("auth/manualServerUrl", false).toBool();
    m_verifyServerCertificate = s.value("auth/verifyServerCertificate", true).toBool();
    m_logLevel = normalizeFaunLogLevel(s.value("diagnostics/logLevel", "info").toString());
    applyFaunLogLevel(m_logLevel);
    m_uiScale = s.value("ui/scale", 1.0).toDouble();
    if (!m_authToken.isEmpty())
        setLoginStatus("Token loaded — connecting...");

    connect(m_nam, &QNetworkAccessManager::sslErrors, this, [this](QNetworkReply *reply, const QList<QSslError> &errors) {
        const QString serverHost = QUrl(m_serverUrl).host();
        if (m_manualServerUrl && !m_verifyServerCertificate && !serverHost.isEmpty() && reply->url().host() == serverHost) {
            qWarning("Ignoring SSL errors for manual Plex server URL: %s", qPrintable(m_serverUrl));
            reply->ignoreSslErrors(errors);
        }
    });
}

void AppContext::setAuthToken(const QString &v) { if (m_authToken != v) { m_authToken = v; QSettings().setValue("auth/token", v); emit authTokenChanged(); } }
void AppContext::setCurrentHubJson(const QString &v) { if (m_currentHubJson != v) { m_currentHubJson = v; emit currentHubJsonChanged(); } }
void AppContext::setHubDataJson(const QString &v) { if (m_hubDataJson != v) { m_hubDataJson = v; emit hubDataJsonChanged(); } }
void AppContext::setHeroItemJson(const QString &v) { if (m_heroItemJson != v) { m_heroItemJson = v; emit heroItemJsonChanged(); } }
void AppContext::setLoginCode(const QString &v) { if (m_loginCode != v) { m_loginCode = v; emit loginCodeChanged(); } }
void AppContext::setLoginStatus(const QString &v) { if (m_loginStatus != v) { m_loginStatus = v; emit loginStatusChanged(); } }
void AppContext::setServerUrl(const QString &v) { if (m_serverUrl != v) { m_serverUrl = v; QSettings().setValue("auth/serverUrl", v); emit serverUrlChanged(); } }
void AppContext::setServerName(const QString &v) { if (m_serverName != v) { m_serverName = v; QSettings().setValue("auth/serverName", v); emit serverNameChanged(); } }
void AppContext::setManualServerUrl(bool v) { if (m_manualServerUrl != v) { m_manualServerUrl = v; QSettings().setValue("auth/manualServerUrl", v); } }
void AppContext::setVerifyServerCertificate(bool v) { if (m_verifyServerCertificate != v) { m_verifyServerCertificate = v; QSettings().setValue("auth/verifyServerCertificate", v); emit verifyServerCertificateChanged(); } }
void AppContext::setLogLevel(const QString &v) {
    const QString normalized = normalizeFaunLogLevel(v);
    if (m_logLevel != normalized) {
        m_logLevel = normalized;
        QSettings().setValue("diagnostics/logLevel", normalized);
        applyFaunLogLevel(normalized);
        emit logLevelChanged();
    }
}
void AppContext::setServersJson(const QString &v) { if (m_serversJson != v) { m_serversJson = v; emit serversJsonChanged(); } }
void AppContext::setSectionsJson(const QString &v) { if (m_sectionsJson != v) { m_sectionsJson = v; emit sectionsJsonChanged(); } }
void AppContext::setNavigationItemsJson(const QString &v) { if (m_navigationItemsJson != v) { m_navigationItemsJson = v; emit navigationItemsJsonChanged(); } }
void AppContext::setSectionDetailJson(const QString &v) { if (m_sectionDetailJson != v) { m_sectionDetailJson = v; emit sectionDetailJsonChanged(); } }
void AppContext::setSectionHubsJson(const QString &v) { if (m_sectionHubsJson != v) { m_sectionHubsJson = v; emit sectionHubsJsonChanged(); } }
void AppContext::setProviderHubsJson(const QString &v) { if (m_providerHubsJson != v) { m_providerHubsJson = v; emit providerHubsJsonChanged(); } }
void AppContext::setSectionCategoriesJson(const QString &v) { if (m_sectionCategoriesJson != v) { m_sectionCategoriesJson = v; emit sectionCategoriesJsonChanged(); } }
void AppContext::setSectionFilterOptionsJson(const QString &v) { if (m_sectionFilterOptionsJson != v) { m_sectionFilterOptionsJson = v; emit sectionFilterOptionsJsonChanged(); } }
void AppContext::setSectionContentsJson(const QString &v) { if (m_sectionContentsJson != v) { m_sectionContentsJson = v; emit sectionContentsJsonChanged(); } }
void AppContext::setItemDetailJson(const QString &v) { if (m_itemDetailJson != v) { m_itemDetailJson = v; emit itemDetailJsonChanged(); } }
void AppContext::setItemExtrasJson(const QString &v) { if (m_itemExtrasJson != v) { m_itemExtrasJson = v; emit itemExtrasJsonChanged(); } }
void AppContext::setItemRelatedHubsJson(const QString &v) { if (m_itemRelatedHubsJson != v) { m_itemRelatedHubsJson = v; emit itemRelatedHubsJsonChanged(); } }
void AppContext::setChildrenJson(const QString &v) { if (m_childrenJson != v) { m_childrenJson = v; emit childrenJsonChanged(); } }
void AppContext::setPersonDetailJson(const QString &v) { if (m_personDetailJson != v) { m_personDetailJson = v; emit personDetailJsonChanged(); } }
void AppContext::setPersonMediaJson(const QString &v) { if (m_personMediaJson != v) { m_personMediaJson = v; emit personMediaJsonChanged(); } }
void AppContext::setUiScale(double v) {
    const double clamped = std::clamp(v, 0.8, 1.5);
    if (!qFuzzyCompare(m_uiScale, clamped)) {
        m_uiScale = clamped;
        QSettings().setValue("ui/scale", clamped);
        emit uiScaleChanged();
    }
}

void AppContext::showToastMessage(const QString &message) {
    const QString trimmed = message.trimmed();
    if (trimmed.isEmpty())
        return;
    qWarning("%s", qPrintable(trimmed));
    m_toastMessage.clear();
    emit toastMessageChanged();
    m_toastMessage = trimmed;
    emit toastMessageChanged();
}

void AppContext::showToast(const QString &message) {
    showToastMessage(message);
}

void AppContext::clearToastMessage() {
    if (m_toastMessage.isEmpty())
        return;
    m_toastMessage.clear();
    emit toastMessageChanged();
}

void AppContext::invalidateDvrCache() {
    for (auto it = m_sectionCache.begin(); it != m_sectionCache.end(); ) {
        if (it.key().contains(QStringLiteral("|livetv-schedule|"))
            || it.key().contains(QStringLiteral("|livetv-recordings|")))
            it = m_sectionCache.erase(it);
        else
            ++it;
    }
}

QJsonArray AppContext::subscriptionsFromTemplate(const QJsonArray &templates) const {
    QJsonArray options;
    for (const auto &tplVal : templates) {
        QJsonObject tpl = tplVal.toObject();
        QJsonArray subs = tpl[QStringLiteral("MediaSubscription")].toArray();
        for (const auto &subVal : subs) {
            QJsonObject sub = subVal.toObject();
            QJsonObject opt;
            opt[QStringLiteral("title")] = sub[QStringLiteral("title")].toString();
            opt[QStringLiteral("type")] = sub[QStringLiteral("type")].toInt();
            opt[QStringLiteral("librarySectionTitle")] = sub[QStringLiteral("librarySectionTitle")].toString();
            opt[QStringLiteral("airingsType")] = sub[QStringLiteral("airingsType")].toString();
            opt[QStringLiteral("parameters")] = sub[QStringLiteral("parameters")].toString();
            options.append(opt);
        }
    }
    return options;
}

void AppContext::browseDvrSchedule(const QString &pageKey, const QString &providerIdentifier) {
    if (m_authToken.isEmpty() || m_serverUrl.isEmpty() || pageKey.isEmpty() || providerIdentifier.isEmpty())
        return;

    const QString cacheKey = QStringLiteral("%1|livetv-schedule|%2").arg(pageKey, providerIdentifier);

    setSectionContentsJson(sectionContentsPayload(pageKey, {}));
    struct ScheduleLoadState {
        bool channelsDone = false;
        bool scheduledDone = false;
        bool subscriptionsDone = false;
        bool publishedInitial = false;
        QJsonArray recordings;
        QJsonArray channels;
        QSet<QString> seenGrabs;
    };
    auto state = std::make_shared<ScheduleLoadState>();
    auto grabMetadata = [](const QJsonObject &grab) {
        QJsonObject metadata = grab[QStringLiteral("Metadata")].toObject();
        if (!metadata.isEmpty())
            return metadata;
        metadata = grab[QStringLiteral("Video")].toObject();
        if (!metadata.isEmpty())
            return metadata;
        return grab;
    };
    auto normalizeEpochSeconds = [](qint64 value) -> qint64 {
        if (value > 100000000000LL)
            return value / 1000;
        return value;
    };
    auto grabTime = [normalizeEpochSeconds](const QJsonObject &metadata, const QString &key) -> qint64 {
        qint64 value = metadata[key].toVariant().toLongLong();
        if (value > 0)
            return normalizeEpochSeconds(value);
        const QJsonArray media = metadata[QStringLiteral("Media")].toArray();
        for (const auto &mVal : media) {
            value = mVal.toObject()[key].toVariant().toLongLong();
            if (value > 0)
                return normalizeEpochSeconds(value);
        }
        return 0;
    };
    auto mergeGrab = [grabMetadata, grabTime](QJsonArray &target, const QJsonArray &source, QSet<QString> &seen) {
        for (const auto &val : source) {
            QJsonObject obj = val.toObject();
            const QJsonObject metadata = grabMetadata(obj);
            QString id = obj[QStringLiteral("id")].toString();
            if (id.isEmpty())
                id = obj[QStringLiteral("key")].toString();
            if (id.isEmpty())
                id = metadata[QStringLiteral("ratingKey")].toString();
            if (id.isEmpty())
                id = metadata[QStringLiteral("key")].toString();
            if (id.isEmpty())
                id = QStringLiteral("%1|%2").arg(metadata[QStringLiteral("title")].toString()).arg(grabTime(metadata, QStringLiteral("beginsAt")));
            if (seen.contains(id))
                continue;
            seen.insert(id);
            target.append(obj);
        }
    };
    auto publish = [this, pageKey, cacheKey, state, grabMetadata, grabTime](bool finalPublish) {
        if (!state->channelsDone || !state->scheduledDone)
            return;
        if (!finalPublish && state->publishedInitial)
            return;
        state->publishedInitial = true;

        // Sort recordings by beginsAt (ascending)
        QVector<QJsonObject> sorted;
        sorted.reserve(state->recordings.size());
        for (const auto &v : state->recordings)
            sorted.append(v.toObject());
        std::sort(sorted.begin(), sorted.end(), [grabMetadata, grabTime](const QJsonObject &a, const QJsonObject &b) {
            return grabTime(grabMetadata(a), QStringLiteral("beginsAt")) < grabTime(grabMetadata(b), QStringLiteral("beginsAt"));
        });
        QJsonArray sortedArr;
        for (const auto &obj : sorted)
            sortedArr.append(obj);

        QJsonArray rows;
        QMap<QString, QJsonObject> channelMap;
        for (const auto &chVal : state->channels) {
            QJsonObject ch = chVal.toObject();
            const QStringList ids = { QStringLiteral("gridKey"), QStringLiteral("channelIdentifier"), QStringLiteral("channel"), QStringLiteral("id") };
            for (const auto &idKey : ids) {
                const QString val = ch[idKey].toString();
                if (!val.isEmpty()) {
                    if (!channelMap.contains(val))
                        channelMap[val] = ch;
                }
            }
        }

        for (const auto &recVal : sortedArr) {
            QJsonObject rec = recVal.toObject();
            QJsonObject metadata = grabMetadata(rec);
            const qint64 beginsAt = grabTime(metadata, QStringLiteral("beginsAt"));
            const qint64 endsAt = grabTime(metadata, QStringLiteral("endsAt"));
            if (metadata.isEmpty() || beginsAt <= 0)
                continue;

            QJsonObject rowItem;
            rowItem[QStringLiteral("mediaSubscriptionID")] = rec[QStringLiteral("mediaSubscriptionID")].toInt();
            rowItem[QStringLiteral("id")] = rec[QStringLiteral("id")].toString();
            rowItem[QStringLiteral("status")] = rec[QStringLiteral("status")].toString();
            rowItem[QStringLiteral("title")] = metadata[QStringLiteral("title")].toString();
            rowItem[QStringLiteral("grandparentTitle")] = metadata[QStringLiteral("grandparentTitle")].toString();
            rowItem[QStringLiteral("parentIndex")] = metadata[QStringLiteral("parentIndex")];
            rowItem[QStringLiteral("index")] = metadata[QStringLiteral("index")];
            rowItem[QStringLiteral("beginsAt")] = beginsAt;
            rowItem[QStringLiteral("endsAt")] = endsAt;
            rowItem[QStringLiteral("thumb")] = metadata[QStringLiteral("thumb")].toString();
            rowItem[QStringLiteral("summary")] = metadata[QStringLiteral("summary")].toString();

            const QJsonArray media = metadata[QStringLiteral("Media")].toArray();
            for (const auto &mVal : media) {
                QJsonObject m = mVal.toObject();
                const QString chId = m[QStringLiteral("channelIdentifier")].toString();
                if (!chId.isEmpty()) {
                    rowItem[QStringLiteral("channelIdentifier")] = chId;
                    rowItem[QStringLiteral("channelTitle")] = m[QStringLiteral("channelTitle")].toString();
                    rowItem[QStringLiteral("channelCallSign")] = m[QStringLiteral("channelCallSign")].toString();
                    rowItem[QStringLiteral("channelVcn")] = m[QStringLiteral("channelVcn")].toString();
                    rowItem[QStringLiteral("videoResolution")] = m[QStringLiteral("videoResolution")].toString();
                    if (channelMap.contains(chId))
                        rowItem[QStringLiteral("channel")] = channelMap[chId];
                    break;
                }
            }

            rows.append(rowItem);
        }

        m_sectionCache[cacheKey] = rows;
        setSectionContentsJson(sectionContentsPayload(pageKey, rows));
    };



    m_client->fetchLiveTvChannels(m_nam, m_serverUrl, m_authToken, providerIdentifier, [state, publish](bool ok, const QString &, const QJsonArray &channels) {
        state->channelsDone = true;
        if (ok)
            state->channels = channels;
        publish(false);
    });

    m_client->fetchScheduledRecordings(m_nam, m_serverUrl, m_authToken, [state, publish, mergeGrab](bool ok, const QString &, const QJsonArray &recordings) {
        state->scheduledDone = true;
        if (ok && !recordings.isEmpty())
            mergeGrab(state->recordings, recordings, state->seenGrabs);
        publish(false);
    });

    m_client->fetchSubscriptions(m_nam, m_serverUrl, m_authToken, true, true, [state, publish, mergeGrab, grabTime](bool ok, const QString &, const QJsonArray &subscriptions) {
        state->subscriptionsDone = true;
        if (ok) {
            int subscriptionGrabCount = 0;
            int subscriptionVideoCount = 0;
            auto appendSubscriptionVideo = [grabTime](QJsonArray *target, const QJsonObject &sub, const QJsonObject &video) {
                const qint64 beginsAt = grabTime(video, QStringLiteral("beginsAt"));
                if (beginsAt <= 0)
                    return;
                QJsonObject grab;
                grab[QStringLiteral("id")] = QStringLiteral("subscription-video|%1|%2|%3")
                    .arg(sub[QStringLiteral("key")].toString(), video[QStringLiteral("key")].toString())
                    .arg(beginsAt);
                grab[QStringLiteral("mediaSubscriptionID")] = sub[QStringLiteral("key")].toString();
                grab[QStringLiteral("status")] = beginsAt < QDateTime::currentSecsSinceEpoch() ? QStringLiteral("complete") : QStringLiteral("scheduled");
                grab[QStringLiteral("Metadata")] = video;
                target->append(grab);
            };
            for (const auto &subVal : subscriptions) {
                const QJsonObject sub = subVal.toObject();
                const QJsonArray grabs = sub[QStringLiteral("MediaGrabOperation")].toArray();
                if (!grabs.isEmpty()) {
                    subscriptionGrabCount += grabs.size();
                    mergeGrab(state->recordings, grabs, state->seenGrabs);
                }

                QJsonArray videoGrabs;
                const QJsonValue videoValue = sub[QStringLiteral("Video")];
                if (videoValue.isObject())
                    appendSubscriptionVideo(&videoGrabs, sub, videoValue.toObject());
                else if (videoValue.isArray()) {
                    for (const auto &videoVal : videoValue.toArray())
                        appendSubscriptionVideo(&videoGrabs, sub, videoVal.toObject());
                }
                if (!videoGrabs.isEmpty())
                    mergeGrab(state->recordings, videoGrabs, state->seenGrabs);
                subscriptionVideoCount += videoGrabs.size();
            }
        }
        publish(true);
    });
}

void AppContext::browseDvrRecordings(const QString &pageKey, const QString &providerIdentifier) {
    if (m_authToken.isEmpty() || m_serverUrl.isEmpty() || pageKey.isEmpty() || providerIdentifier.isEmpty())
        return;

    const QString cacheKey = QStringLiteral("%1|livetv-recordings|%2").arg(pageKey, providerIdentifier);
    if (m_sectionCache.contains(cacheKey)) {
        setSectionContentsJson(sectionContentsPayload(pageKey, m_sectionCache[cacheKey]));
        return;
    }

    setSectionContentsJson(sectionContentsPayload(pageKey, {}));
    m_client->fetchSubscriptions(m_nam, m_serverUrl, m_authToken, true, true, [this, pageKey, cacheKey](bool ok, const QString &error, const QJsonArray &subscriptions) {
        if (!ok) {
            showToastMessage(QStringLiteral("Could not load recordings: %1").arg(error));
            return;
        }

        QJsonArray items;
        for (const auto &subVal : subscriptions) {
            QJsonObject sub = subVal.toObject();
            QJsonObject item;
            item[QStringLiteral("key")] = sub[QStringLiteral("key")].toString();
            item[QStringLiteral("title")] = sub[QStringLiteral("title")].toString();
            item[QStringLiteral("type")] = sub[QStringLiteral("type")].toInt();
            item[QStringLiteral("librarySectionTitle")] = sub[QStringLiteral("librarySectionTitle")].toString();
            item[QStringLiteral("airingsType")] = sub[QStringLiteral("airingsType")].toString();
            item[QStringLiteral("thumb")] = sub[QStringLiteral("thumb")].toString();

            // Check grab operations for next recording time
            const QJsonArray grabs = sub[QStringLiteral("MediaGrabOperation")].toArray();
            qint64 nextRecording = 0;
            QString status;
            for (const auto &gVal : grabs) {
                QJsonObject g = gVal.toObject();
                const QString gStatus = g[QStringLiteral("status")].toString();
                qint64 beginsAt = 0;
                const QJsonObject gMeta = g[QStringLiteral("Metadata")].toObject();
                if (!gMeta.isEmpty())
                    beginsAt = gMeta[QStringLiteral("beginsAt")].toVariant().toLongLong();
                if (status.isEmpty())
                    status = gStatus;
                if (beginsAt > 0 && (nextRecording == 0 || beginsAt < nextRecording))
                    nextRecording = beginsAt;
            }
            if (nextRecording > 0)
                item[QStringLiteral("nextRecording")] = nextRecording;
            if (!status.isEmpty())
                item[QStringLiteral("status")] = status;
            else
                item[QStringLiteral("status")] = QStringLiteral("active");

            items.append(item);
        }

        m_sectionCache[cacheKey] = items;
        setSectionContentsJson(sectionContentsPayload(pageKey, items));
    });
}

void AppContext::requestRecordingOptions(const QString &programJson) {
    m_recordingOptionsJson = QStringLiteral("[]");
    emit recordingOptionsJsonChanged();

    if (m_authToken.isEmpty() || m_serverUrl.isEmpty()) {
        showToastMessage(QStringLiteral("Not connected to server"));
        return;
    }

    m_recordingProgram = QJsonDocument::fromJson(programJson.toUtf8()).object();
    QString guid;
    const auto checkField = [&](const QString &key) {
        const QString val = m_recordingProgram[key].toString();
        if (!val.isEmpty()) {
            guid = val;
            return true;
        }
        return false;
    };

    if (!checkField(QStringLiteral("guid")))
        checkField(QStringLiteral("ratingKey"));

    if (guid.isEmpty()) {
        showToastMessage(QStringLiteral("Cannot record: program has no identifier"));
        return;
    }

    auto handleTemplate = [this](bool ok, const QString &error, const QJsonArray &templates) {
        if (!ok || templates.isEmpty()) {
            showToastMessage(error.isEmpty() ? QStringLiteral("No recording options available") : error);
            return;
        }
        m_recordingTemplateData = templates;
        QJsonArray options = subscriptionsFromTemplate(templates);
        m_recordingOptionsJson = QString::fromUtf8(QJsonDocument(options).toJson(QJsonDocument::Compact));
        emit recordingOptionsJsonChanged();
    };

    m_client->fetchSubscriptionTemplate(m_nam, m_serverUrl, m_authToken, guid, handleTemplate);
}

void AppContext::createRecording(int optionIndex) {
    if (optionIndex < 0 || optionIndex >= m_recordingTemplateData.size()) {
        showToastMessage(QStringLiteral("Invalid recording option"));
        return;
    }

    QJsonObject tpl = m_recordingTemplateData[optionIndex].toObject();
    QJsonArray subs = tpl[QStringLiteral("MediaSubscription")].toArray();
    if (subs.isEmpty()) {
        showToastMessage(QStringLiteral("No subscription data in template"));
        return;
    }

    const QString params = subs.first().toObject()[QStringLiteral("parameters")].toString();
    if (params.isEmpty()) {
        showToastMessage(QStringLiteral("Invalid recording parameters"));
        return;
    }

    m_recordingOptionsJson = QStringLiteral("[]");
    emit recordingOptionsJsonChanged();

    m_client->createSubscription(m_nam, m_serverUrl, m_authToken, QUrlQuery(params), [this](bool ok, const QString &error, const QJsonArray &) {
        if (ok) {
            showToastMessage(QStringLiteral("Recording scheduled"));
            invalidateDvrCache();
        } else {
            showToastMessage(QStringLiteral("Failed to schedule recording: %1").arg(error));
        }
    });
}

void AppContext::cancelScheduledRecording(const QString &operationId) {
    if (operationId.isEmpty()) {
        showToastMessage(QStringLiteral("Missing recording operation ID"));
        return;
    }

    m_client->cancelGrabOperation(m_nam, m_serverUrl, m_authToken, operationId, [this](bool ok, const QString &error) {
        if (ok) {
            showToastMessage(QStringLiteral("Recording cancelled"));
            invalidateDvrCache();
        } else {
            showToastMessage(QStringLiteral("Failed to cancel recording: %1").arg(error));
        }
    });
}

void AppContext::deleteSubscription(const QString &subscriptionId) {
    if (subscriptionId.isEmpty()) {
        showToastMessage(QStringLiteral("Missing subscription ID"));
        return;
    }

    m_client->deleteSubscription(m_nam, m_serverUrl, m_authToken, subscriptionId, [this](bool ok, const QString &error) {
        if (ok) {
            showToastMessage(QStringLiteral("Subscription removed"));
            invalidateDvrCache();
        } else {
            showToastMessage(QStringLiteral("Failed to delete subscription: %1").arg(error));
        }
    });
}

void AppContext::reloadDvrGuide(const QString &providerIdentifier) {
    if (m_authToken.isEmpty() || m_serverUrl.isEmpty() || providerIdentifier.isEmpty())
        return;

    const QString dvrId = liveTvDvrIdFromProviderIdentifier(providerIdentifier);
    if (dvrId.isEmpty()) {
        showToastMessage(QStringLiteral("Could not determine DVR ID"));
        return;
    }

    m_client->reloadDvrGuide(m_nam, m_serverUrl, m_authToken, dvrId, [this](bool ok, const QString &error) {
        if (ok) {
            showToastMessage(QStringLiteral("Guide reload triggered"));
            invalidateDvrCache();
        } else {
            showToastMessage(QStringLiteral("Failed to reload guide: %1").arg(error));
        }
    });
}

void AppContext::applyServerConnection(const QString &serverUrl, const QString &serverName, bool manual) {
    const QString url = serverUrl.trimmed();
    if (url.isEmpty())
        return;

    setManualServerUrl(manual);
    setServerUrl(url);
    setServerName(serverName.isEmpty() ? manualServerDisplayName(url) : serverName);
}

void AppContext::clearServerConnection() {
    setManualServerUrl(false);
    setServerUrl({});
    setServerName({});
}

bool AppContext::findAvailableServerByUrl(const QString &serverUrl, MediaServer *match) const {
    for (const auto &server : m_availableServers) {
        if (server.uri == serverUrl) {
            if (match)
                *match = server;
            return true;
        }
    }
    return false;
}

void AppContext::trySavedAuth() {
    if (m_authToken.isEmpty()) {
        startDeviceLogin();
        return;
    }
    setLoginStatus("Connecting...");
    m_client->fetchResources(m_nam, m_authToken, [this](bool ok, const QString &error, const QVector<MediaServer> &servers) {
        if (!ok) {
            qWarning("Failed to fetch Plex resources with saved token: %s", qPrintable(error));
            setAuthToken({});
            clearServerConnection();
            setAvailableServers({});
            setLoginStatus("Saved Plex login expired — enter a new link code");
            startDeviceLogin();
            return;
        }

        setAvailableServers(servers);
        if (servers.isEmpty()) {
            if (m_manualServerUrl && !m_serverUrl.isEmpty()) {
                refreshHubs();
            } else {
                clearServerConnection();
                setLoginStatus("No Plex server found for this account");
            }
            return;
        }

        selectSavedOrFallbackServer(servers);
        refreshHubs();
    });
}

void AppContext::startDeviceLogin() {
    if (m_loginInFlight) return;
    m_loginInFlight = true;
    setLoginStatus("Requesting code...");
    m_client->requestPin(m_nam, [this](bool ok, const QString &error, qint64 id, const QString &code, const QString &authToken) {
        m_loginInFlight = false;
        if (!ok) {
            qWarning("Failed to start device login: %s", qPrintable(error));
            if (error.contains("Too Many Requests"))
                setLoginStatus("Rate limited — wait a moment and try again");
            else
                setLoginStatus("Failed to start login");
            return;
        }
        qDebug("Got PIN code: %s (id: %lld)", qPrintable(code), id);
        setLoginCode(code);
        setLoginStatus("Enter code at https://plex.tv/link");
        m_pinId = id;
        if (!authToken.isEmpty())
            setAuthToken(authToken);
    });
}

void AppContext::pollDeviceLogin() {
    if (m_pinId == 0) return;
    if (m_loginInFlight) return;  // skip if previous poll still in flight
    m_loginInFlight = true;
    m_client->checkPin(m_nam, m_pinId, [this](bool ok, const QString &error, qint64, const QString &, const QString &authToken) {
        m_loginInFlight = false;
        if (!ok) {
            qWarning("Failed to poll pin: %s", qPrintable(error));
            if (error.contains("Too Many Requests")) {
                m_pinId = 0;
                setLoginStatus("Rate limited — restart login in a moment");
                setLoginCode({});
            }
            return;
        }
        if (!authToken.isEmpty()) {
            m_pinId = 0;
            setAuthToken(authToken);
            setLoginCode({});
            setManualServerUrl(false);
            setLoginStatus("Authenticated");

            m_client->fetchResources(m_nam, m_authToken, [this](bool ok, const QString &error, const QVector<MediaServer> &servers) {
                if (!ok) {
                    qWarning("Failed to fetch Plex resources after login: %s", qPrintable(error));
                    setLoginStatus("Authenticated, but failed to fetch Plex servers");
                    return;
                }

                setAvailableServers(servers);
                if (servers.isEmpty()) {
                    if (m_manualServerUrl && !m_serverUrl.isEmpty()) {
                        refreshHubs();
                    } else {
                        clearServerConnection();
                        setLoginStatus("No Plex server found for this account");
                    }
                    return;
                }

                selectSavedOrFallbackServer(servers);
                refreshHubs();
            });
        }
    });
}

void AppContext::refreshHubs() {
    if (m_authToken.isEmpty()) {
        qWarning("Missing auth token");
        return;
    }
    if (m_serverUrl.isEmpty()) {
        qWarning("Missing server URL");
        setLoginStatus("No Plex server selected");
        return;
    }
    m_hubAttemptedServerUrls.clear();
    fetchHubsForCurrentServer();
}

void AppContext::fetchHubsForCurrentServer() {
    if (m_authToken.isEmpty() || m_serverUrl.isEmpty())
        return;

    m_hubAttemptedServerUrls.insert(m_serverUrl);
    m_client->fetchHubs(m_nam, m_serverUrl, m_authToken, [this](bool ok, const QString &error, const QVector<HubInfo> &hubs) {
        if (!ok) {
            qWarning("Failed to fetch hubs: %s", qPrintable(error));
            if (selectFallbackServer()) {
                qWarning("Retrying hubs with Plex server connection: %s", qPrintable(m_serverUrl));
                fetchHubsForCurrentServer();
            } else if (m_manualServerUrl && error.contains("host name did not match", Qt::CaseInsensitive)) {
                setLoginStatus("Manual HTTPS certificate mismatch — use HTTP or disable certificate verification");
            } else if (m_manualServerUrl && error.contains("SSL handshake failed", Qt::CaseInsensitive)) {
                setLoginStatus("Manual HTTPS TLS failed — use HTTP or disable certificate verification");
            } else {
                setLoginStatus("Failed to connect to Plex server");
            }
            return;
        }
        if (m_manualServerUrl)
            setServerName(manualServerDisplayName(m_serverUrl));
        setLoginStatus("Connected");
        m_hubs = hubs;
        QJsonArray arr;
        for (const auto &h : hubs) arr.append(h.toJson());
        setHubDataJson(QString::fromUtf8(QJsonDocument(arr).toJson(QJsonDocument::Compact)));

        for (const auto &h : hubs) {
            if (!h.items.isEmpty()) {
                QJsonObject obj = h.items.first().toJson();
                setHeroItemJson(QString::fromUtf8(QJsonDocument(obj).toJson(QJsonDocument::Compact)));
                break;
            }
        }
        refreshSections();
    });
}

void AppContext::browseSection(const QString &sectionKey) {
    if (m_authToken.isEmpty() || m_serverUrl.isEmpty()) return;
    m_currentSectionKey = sectionKey;
    m_currentSectionContentCacheKey = sectionKey;
    setSectionDetailJson(sectionObjectPayload(sectionKey, {}));
    setSectionHubsJson(sectionArrayPayload(sectionKey, {}));
    setSectionCategoriesJson(sectionArrayPayload(sectionKey, {}));
    setSectionFilterOptionsJson("[]");
    setSectionContentsJson(sectionContentsPayload(sectionKey, {}));

    m_client->fetchSectionDetails(m_nam, m_serverUrl, m_authToken, sectionKey, [this, sectionKey](bool ok, const QString &error, const QJsonObject &details) {
        if (sectionKey != m_currentSectionKey)
            return;
        if (ok) {
            setSectionDetailJson(sectionObjectPayload(sectionKey, details));
        } else {
            qWarning("Failed to fetch section details: %s", qPrintable(error));
        }
    });

    m_client->fetchSectionHubs(m_nam, m_serverUrl, m_authToken, sectionKey, [this, sectionKey](bool ok, const QString &error, const QVector<HubInfo> &hubs) {
        if (sectionKey != m_currentSectionKey)
            return;
        if (ok) {
            QJsonArray arr;
            for (const auto &h : hubs)
                arr.append(h.toJson());
            setSectionHubsJson(sectionArrayPayload(sectionKey, arr));
        } else {
            qWarning("Failed to fetch section hubs: %s", qPrintable(error));
        }
    });

    m_client->fetchSectionCategories(m_nam, m_serverUrl, m_authToken, sectionKey, [this, sectionKey](bool ok, const QString &error, const QJsonArray &categories) {
        if (sectionKey != m_currentSectionKey)
            return;
        if (ok) {
            setSectionCategoriesJson(sectionArrayPayload(sectionKey, categories));
        } else {
            qWarning("Failed to fetch section categories: %s", qPrintable(error));
        }
    });

    if (m_sectionCache.contains(sectionKey)) {
        setSectionContentsJson(sectionContentsPayload(sectionKey, m_sectionCache[sectionKey]));
        return;
    }
    m_client->fetchSectionContents(m_nam, m_serverUrl, m_authToken, sectionKey, [this, sectionKey](bool ok, const QString &, const QJsonArray &contents) {
        if (sectionKey != m_currentSectionKey || m_currentSectionContentCacheKey != sectionKey)
            return;
        if (ok) {
            m_sectionCache[sectionKey] = contents;
            setSectionContentsJson(sectionContentsPayload(sectionKey, contents));
        }
    });
}

void AppContext::browseSectionContent(const QString &sectionKey, const QString &contentKey) {
    if (m_authToken.isEmpty() || m_serverUrl.isEmpty()) return;
    if (sectionKey != m_currentSectionKey)
        return;
    const QString cacheKey = sectionKey + "|" + contentKey;
    m_currentSectionContentCacheKey = cacheKey;
    if (m_sectionCache.contains(cacheKey)) {
        setSectionContentsJson(sectionContentsPayload(sectionKey, m_sectionCache[cacheKey]));
        return;
    }
    setSectionContentsJson(sectionContentsPayload(sectionKey, {}));

    const QString photoFlatPrefix = QStringLiteral("/__faun/photo-flat/");
    if (contentKey.startsWith(photoFlatPrefix)) {
        const QString photoSectionKey = contentKey.mid(photoFlatPrefix.size()).section('?', 0, 0);
        const QString albumsKey = QStringLiteral("/library/sections/") + photoSectionKey + QStringLiteral("/all");
        m_client->fetchSectionContentsByKey(m_nam, m_serverUrl, m_authToken, albumsKey, [this, sectionKey, cacheKey](bool ok, const QString &error, const QJsonArray &albums) {
            if (sectionKey != m_currentSectionKey || cacheKey != m_currentSectionContentCacheKey)
                return;
            if (!ok) {
                qWarning("Failed to fetch photo albums for flat photo view: %s", qPrintable(error));
                return;
            }

            auto index = std::make_shared<int>(0);
            auto photos = std::make_shared<QJsonArray>();
            auto fetchNext = std::make_shared<std::function<void()>>();

            *fetchNext = [this, sectionKey, cacheKey, albums, index, photos, fetchNext]() {
                if (sectionKey != m_currentSectionKey || cacheKey != m_currentSectionContentCacheKey)
                    return;
                while (*index < albums.size()) {
                    const QJsonObject album = albums.at((*index)++).toObject();
                    const QString albumKey = itemRatingKey(album);
                    if (albumKey.isEmpty())
                        continue;

                    m_client->fetchChildren(m_nam, m_serverUrl, m_authToken, albumKey, [this, sectionKey, cacheKey, albums, index, photos, fetchNext](bool childrenOk, const QString &, const QJsonArray &children) {
                        if (sectionKey != m_currentSectionKey || cacheKey != m_currentSectionContentCacheKey)
                            return;
                        if (childrenOk) {
                            for (const auto &value : children) {
                                const QJsonObject child = value.toObject();
                                if (itemSubtype(child) == "photo")
                                    photos->append(child);
                            }
                        }
                        (*fetchNext)();
                    });
                    return;
                }

                m_sectionCache[cacheKey] = *photos;
                setSectionContentsJson(sectionContentsPayload(sectionKey, *photos));
            };

            (*fetchNext)();
        });
        return;
    }

    m_client->fetchSectionContentsByKey(m_nam, m_serverUrl, m_authToken, contentKey, [this, sectionKey, cacheKey](bool ok, const QString &error, const QJsonArray &contents) {
        if (sectionKey != m_currentSectionKey || cacheKey != m_currentSectionContentCacheKey)
            return;
        if (ok) {
            if (contents.isEmpty() && cacheKey == m_currentSectionContentCacheKey && currentSectionContentsHaveItems(m_sectionContentsJson)) {
                qWarning("Ignoring empty section content refresh for current key: %s", qPrintable(cacheKey));
                return;
            }
            m_sectionCache[cacheKey] = contents;
            setSectionContentsJson(sectionContentsPayload(sectionKey, contents));
        } else {
            qWarning("Failed to fetch section content: %s", qPrintable(error));
        }
    });
}

void AppContext::browseProviderHubs(const QString &pageKey, const QString &hubKey) {
    if (m_authToken.isEmpty() || m_serverUrl.isEmpty() || pageKey.isEmpty() || hubKey.isEmpty())
        return;

    setProviderHubsJson(sectionArrayPayload(pageKey, {}));
    m_client->fetchHubsByKey(m_nam, m_serverUrl, m_authToken, hubKey, [this, pageKey](bool ok, const QString &error, const QVector<HubInfo> &hubs) {
        if (!ok) {
            qWarning("Failed to fetch provider hubs: %s", qPrintable(error));
            showToastMessage(error.isEmpty() ? QStringLiteral("Could not load provider hubs") : QStringLiteral("Could not load provider hubs: %1").arg(error));
            return;
        }

        QJsonArray arr;
        for (const auto &hub : hubs)
            arr.append(hub.toJson());
        setProviderHubsJson(sectionArrayPayload(pageKey, arr));
    });
}

void AppContext::browseProviderContent(const QString &pageKey, const QString &contentKey) {
    if (m_authToken.isEmpty() || m_serverUrl.isEmpty() || pageKey.isEmpty() || contentKey.isEmpty())
        return;

    const QString cacheKey = pageKey + "|" + contentKey;
    if (m_sectionCache.contains(cacheKey)) {
        setSectionContentsJson(sectionContentsPayload(pageKey, m_sectionCache[cacheKey]));
        return;
    }

    setSectionContentsJson(sectionContentsPayload(pageKey, {}));
    m_client->fetchSectionContentsByKey(m_nam, m_serverUrl, m_authToken, contentKey, [this, pageKey, cacheKey](bool ok, const QString &error, const QJsonArray &contents) {
        if (!ok) {
            qWarning("Failed to fetch provider content: %s", qPrintable(error));
            showToastMessage(error.isEmpty() ? QStringLiteral("Could not load provider content") : QStringLiteral("Could not load provider content: %1").arg(error));
            return;
        }

        m_sectionCache[cacheKey] = contents;
        setSectionContentsJson(sectionContentsPayload(pageKey, contents));
    });
}

void AppContext::browseLiveTvChannels(const QString &pageKey, const QString &providerIdentifier) {
    if (m_authToken.isEmpty() || m_serverUrl.isEmpty() || pageKey.isEmpty() || providerIdentifier.isEmpty())
        return;

    const QString cacheKey = pageKey + "|livetv-channels|" + providerIdentifier;
    if (m_sectionCache.contains(cacheKey)) {
        setSectionContentsJson(sectionContentsPayload(pageKey, m_sectionCache[cacheKey]));
        return;
    }

    setSectionContentsJson(sectionContentsPayload(pageKey, {}));
    m_client->fetchLiveTvChannels(m_nam, m_serverUrl, m_authToken, providerIdentifier, [this, pageKey, cacheKey](bool ok, const QString &error, const QJsonArray &channels) {
        if (!ok) {
            qWarning("Failed to fetch Live TV channels: %s", qPrintable(error));
            showToastMessage(error.isEmpty() ? QStringLiteral("Could not load Live TV channels") : QStringLiteral("Could not load Live TV channels: %1").arg(error));
            return;
        }

        m_sectionCache[cacheKey] = channels;
        setSectionContentsJson(sectionContentsPayload(pageKey, channels));
    });
}

void AppContext::browseLiveTvGuide(const QString &pageKey, const QString &providerIdentifier, qint64 beginsAt, qint64 endsAt) {
    if (m_authToken.isEmpty() || m_serverUrl.isEmpty() || pageKey.isEmpty() || providerIdentifier.isEmpty())
        return;
    if (beginsAt <= 0 || endsAt <= beginsAt)
        return;

    const QString cacheKey = QStringLiteral("%1|livetv-guide|%2|%3|%4").arg(pageKey, providerIdentifier).arg(beginsAt).arg(endsAt);
    if (m_sectionCache.contains(cacheKey)) {
        setSectionContentsJson(sectionContentsPayload(pageKey, m_sectionCache[cacheKey]));
        return;
    }

    setSectionContentsJson(sectionContentsPayload(pageKey, {}));
    struct GuideLoadState {
        bool channelsDone = false;
        bool guideDone = false;
        bool channelsOk = false;
        bool guideOk = false;
        QString guideError;
        QJsonArray channels;
        QJsonArray programs;
    };
    auto state = std::make_shared<GuideLoadState>();
    auto finish = [this, pageKey, cacheKey, state]() {
        if (!state->channelsDone || !state->guideDone)
            return;
        if (!state->guideOk) {
            qWarning("Failed to fetch Live TV guide: %s", qPrintable(state->guideError));
            showToastMessage(state->guideError.isEmpty() ? QStringLiteral("Could not load Live TV guide") : QStringLiteral("Could not load Live TV guide: %1").arg(state->guideError));
            return;
        }

        const QJsonArray rows = liveTvGuideRowsFromPrograms(state->programs, state->channelsOk ? state->channels : QJsonArray{});

        // Try triggering a DVR guide reload in background for future grid data
        if (m_sectionCache.contains(QStringLiteral("_dvr_reload_triggered")))
            ;

        qWarning().noquote() << "LIVE_TV_GUIDE_ROW_COUNT" << rows.size();
        m_sectionCache[cacheKey] = rows;
        setSectionContentsJson(sectionContentsPayload(pageKey, rows));
    };

    m_client->fetchLiveTvChannels(m_nam, m_serverUrl, m_authToken, providerIdentifier, [state, finish](bool ok, const QString &error, const QJsonArray &channels) {
        if (!ok)
            qWarning("Failed to fetch Live TV guide channels: %s", qPrintable(error));
        state->channelsDone = true;
        state->channelsOk = ok;
        state->channels = channels;
        finish();
    });

    m_client->fetchLiveTvGuide(m_nam, m_serverUrl, m_authToken, providerIdentifier, beginsAt, endsAt, [state, finish](bool ok, const QString &error, const QJsonArray &programs) {
        state->guideDone = true;
        state->guideOk = ok;
        state->guideError = error;
        state->programs = programs;
        finish();
    });
}

void AppContext::prepareLiveTvChannelPlayback(const QString &providerIdentifier, const QVariant &channel) {
    if (m_authToken.isEmpty() || m_serverUrl.isEmpty() || providerIdentifier.isEmpty())
        return;

    QJsonObject channelObject;
    if (channel.typeId() == QMetaType::QString)
        channelObject = QJsonDocument::fromJson(channel.toString().toUtf8()).object();
    else
        channelObject = QJsonObject::fromVariantMap(channel.toMap());

    const QString dvrId = liveTvDvrIdFromProviderIdentifier(providerIdentifier);
    const QString channelIdentifier = liveTvChannelIdentifier(channelObject);
    qWarning().noquote() << "LIVE_TV_PLAYBACK_REQUEST provider" << providerIdentifier
                         << "dvrId" << dvrId
                         << "channelIdentifier" << channelIdentifier
                         << "channel" << QString::fromUtf8(QJsonDocument(channelObject).toJson(QJsonDocument::Compact));
    if (dvrId.isEmpty() || channelIdentifier.isEmpty()) {
        qWarning("Live TV playback missing identifiers. provider=%s channel=%s", qPrintable(providerIdentifier), qPrintable(QString::fromUtf8(QJsonDocument(channelObject).toJson(QJsonDocument::Compact))));
        showToastMessage(QStringLiteral("Could not start Live TV: missing channel identifier"));
        return;
    }

    setPlaybackStreamUrl("");
    setResumeOffsetMs(0);
    setPlaybackResumePending(false);
    m_pendingResumeStreamUrl.clear();
    m_suppressResume = true;
    m_playbackSessionId = generateTranscodeSessionId();
    m_transcodeSessionId = generateTranscodeSessionId();
    ++m_playbackRequestSerial;

    m_client->tuneLiveTvChannel(m_nam, m_serverUrl, m_authToken, dvrId, channelIdentifier, [this, channelObject](bool ok, const QString &error, const QJsonArray &metadata) {
        qWarning().noquote() << "LIVE_TV_PLAYBACK_TUNE_CALLBACK ok" << ok
                             << "error" << error
                             << "metadata" << QString::fromUtf8(QJsonDocument(metadata).toJson(QJsonDocument::Compact));
        if (!ok || metadata.isEmpty()) {
            qWarning("Failed to tune Live TV channel: %s", qPrintable(error));
            if (!m_playbackStreamUrl.isEmpty()) {
                qWarning().noquote() << "LIVE_TV_PLAYBACK_TUNE_FAILURE_SUPPRESSED stream already active";
                return;
            }
            showToastMessage(error.isEmpty() ? QStringLiteral("Could not start Live TV") : QStringLiteral("Could not start Live TV: %1").arg(error));
            return;
        }

        QJsonObject item = metadata.first().toObject();
        if (item["title"].toString().isEmpty())
            item["title"] = channelObject["title"].toString(channelObject["callsign"].toString(QStringLiteral("Live TV")));
        qWarning().noquote() << "LIVE_TV_PLAYBACK_SELECTED_ITEM" << QString::fromUtf8(QJsonDocument(item).toJson(QJsonDocument::Compact));
        m_currentPlaybackItem = item;
        m_playQueue = QJsonArray{item};
        setPlayQueueJson(QString::fromUtf8(QJsonDocument(m_playQueue).toJson(QJsonDocument::Compact)));
        setPlayQueueIndexValue(0);
        if (m_playbackQuality != QStringLiteral("original")) {
            m_playbackQuality = QStringLiteral("original");
            emit playbackQualityChanged();
        }
        setPlaybackQualityOptionsJson("[]");
        setPlaybackAudioStreamId({});
        setPlaybackSubtitleStreamId(QStringLiteral("0"));
        setPlaybackItemJson(QString::fromUtf8(QJsonDocument(item).toJson(QJsonDocument::Compact)));
        if (m_playbackItemChaptersJson != QStringLiteral("[]")) {
            m_playbackItemChaptersJson = QStringLiteral("[]");
            emit playbackItemChaptersJsonChanged();
        }

        const QString partKey = firstPartKey(item);
        const QString streamUrl = streamUrlForPlaybackItem(item, QStringLiteral("original"));
        qWarning().noquote() << "LIVE_TV_PLAYBACK_PART_KEY" << partKey;
        qWarning().noquote() << "LIVE_TV_PLAYBACK_ITEM_KEY" << item[QStringLiteral("key")].toString();
        if (streamUrl.isEmpty()) {
            qWarning("Live TV tune response missing playable part. item=%s", qPrintable(QString::fromUtf8(QJsonDocument(item).toJson(QJsonDocument::Compact))));
            showToastMessage(QStringLiteral("Could not start Live TV: missing stream URL"));
            return;
        }

        setPlaybackStreamUrl(streamUrl);
    });
}

void AppContext::fetchSectionFilterOptions(const QString &filterKey) {
    if (m_authToken.isEmpty() || m_serverUrl.isEmpty() || filterKey.isEmpty()) return;
    const QString cacheKey = m_serverUrl + "|" + filterKey;
    if (m_sectionFilterOptionsCache.contains(cacheKey)) {
        setSectionFilterOptionsJson("[]");
        setSectionFilterOptionsJson(QString::fromUtf8(QJsonDocument(m_sectionFilterOptionsCache[cacheKey]).toJson(QJsonDocument::Compact)));
        return;
    }

    setSectionFilterOptionsJson("[]");
    m_client->fetchSectionFilterOptions(m_nam, m_serverUrl, m_authToken, filterKey, [this, cacheKey](bool ok, const QString &error, const QJsonArray &options) {
        if (ok) {
            m_sectionFilterOptionsCache[cacheKey] = options;
            setSectionFilterOptionsJson(QString::fromUtf8(QJsonDocument(options).toJson(QJsonDocument::Compact)));
        } else {
            qWarning("Failed to fetch section filter options: %s", qPrintable(error));
        }
    });
}

void AppContext::showItemDetail(const QString &ratingKey) {
    if (m_authToken.isEmpty() || m_serverUrl.isEmpty()) return;
    const quint64 requestSerial = ++m_itemDetailRequestSerial;
    setItemDetailJson("{}");
    setItemExtrasJson("[]");
    setItemRelatedHubsJson("[]");
    fetchItemDiscoveryData(ratingKey, requestSerial);
    m_client->fetchItemDetails(m_nam, m_serverUrl, m_authToken, ratingKey, [this, requestSerial](bool ok, const QString &error, const QJsonArray &metadata) {
        if (requestSerial != m_itemDetailRequestSerial)
            return;
        if (ok && !metadata.isEmpty()) {
            setItemDetailJson(QString::fromUtf8(QJsonDocument(metadata.first().toObject()).toJson(QJsonDocument::Compact)));
            return;
        }
        showToastMessage(error.isEmpty() ? QStringLiteral("Could not load item details") : QStringLiteral("Could not load item details: %1").arg(error));
    });
}

void AppContext::fetchItemDiscoveryData(const QString &ratingKey, quint64 requestSerial) {
    if (ratingKey.isEmpty())
        return;

    m_client->fetchItemExtras(m_nam, m_serverUrl, m_authToken, ratingKey, [this, requestSerial](bool ok, const QString &, const QJsonArray &extras) {
        if (requestSerial != m_itemDetailRequestSerial)
            return;
        if (ok)
            setItemExtrasJson(QString::fromUtf8(QJsonDocument(extras).toJson(QJsonDocument::Compact)));
    });

    m_client->fetchRelatedHubs(m_nam, m_serverUrl, m_authToken, ratingKey, [this, ratingKey, requestSerial](bool ok, const QString &, const QVector<HubInfo> &hubs) {
        if (requestSerial != m_itemDetailRequestSerial)
            return;
        if (ok && !hubs.isEmpty()) {
            QJsonArray arr;
            for (const auto &hub : hubs) {
                if (!hub.itemList.isEmpty() || !hub.items.isEmpty())
                    arr.append(hub.toJson());
            }
            if (!arr.isEmpty()) {
                setItemRelatedHubsJson(QString::fromUtf8(QJsonDocument(arr).toJson(QJsonDocument::Compact)));
                return;
            }
        }

        m_client->fetchSimilarItems(m_nam, m_serverUrl, m_authToken, ratingKey, [this, requestSerial](bool similarOk, const QString &, const QJsonArray &items) {
            if (requestSerial != m_itemDetailRequestSerial)
                return;
            if (!similarOk || items.isEmpty())
                return;

            QJsonObject hub;
            hub["title"] = QStringLiteral("More Like This");
            hub["hub_type"] = QStringLiteral("similar");
            hub["size"] = items.size();
            hub["items"] = items;
            setItemRelatedHubsJson(QString::fromUtf8(QJsonDocument(QJsonArray{hub}).toJson(QJsonDocument::Compact)));
        });
    });
}

void AppContext::browseChildren(const QString &ratingKey) {
    if (m_authToken.isEmpty() || m_serverUrl.isEmpty()) return;
    const quint64 requestSerial = ++m_childrenRequestSerial;
    setChildrenJson("[]");
    m_client->fetchChildren(m_nam, m_serverUrl, m_authToken, ratingKey, [this, ratingKey, requestSerial](bool ok, const QString &error, const QJsonArray &children) {
        if (requestSerial != m_childrenRequestSerial)
            return;
        if (ok) {
            m_childrenCache[ratingKey] = children;
            setChildrenJson(QString::fromUtf8(QJsonDocument(children).toJson(QJsonDocument::Compact)));
            return;
        }
        showToastMessage(error.isEmpty() ? QStringLiteral("Could not load items") : QStringLiteral("Could not load items: %1").arg(error));
    });
}

void AppContext::browsePlaylistItems(const QString &playlistKey) {
    if (m_authToken.isEmpty() || m_serverUrl.isEmpty() || playlistKey.isEmpty()) return;
    const quint64 requestSerial = ++m_childrenRequestSerial;
    setChildrenJson("[]");
    m_client->fetchPlaylistItems(m_nam, m_serverUrl, m_authToken, playlistKey, [this, playlistKey, requestSerial](bool ok, const QString &error, const QJsonArray &items) {
        if (requestSerial != m_childrenRequestSerial)
            return;
        if (ok) {
            m_childrenCache[playlistKey] = items;
            setChildrenJson(QString::fromUtf8(QJsonDocument(items).toJson(QJsonDocument::Compact)));
            return;
        }
        showToastMessage(error.isEmpty() ? QStringLiteral("Could not load playlist") : QStringLiteral("Could not load playlist: %1").arg(error));
    });
}

void AppContext::browseFlattenedPhotoChildren(const QString &ratingKey) {
    if (m_authToken.isEmpty() || m_serverUrl.isEmpty() || ratingKey.isEmpty()) return;
    const quint64 requestSerial = ++m_childrenRequestSerial;
    setChildrenJson("[]");

    auto pendingKeys = std::make_shared<QStringList>();
    auto visitedKeys = std::make_shared<QSet<QString>>();
    auto mediaItems = std::make_shared<QJsonArray>();
    auto fetchNext = std::make_shared<std::function<void()>>();

    pendingKeys->append(ratingKey);

    *fetchNext = [this, requestSerial, ratingKey, pendingKeys, visitedKeys, mediaItems, fetchNext]() {
        if (requestSerial != m_childrenRequestSerial)
            return;

        while (!pendingKeys->isEmpty()) {
            const QString nextKey = pendingKeys->takeFirst();
            if (nextKey.isEmpty() || visitedKeys->contains(nextKey))
                continue;

            visitedKeys->insert(nextKey);
            m_client->fetchChildren(m_nam, m_serverUrl, m_authToken, nextKey, [this, requestSerial, ratingKey, pendingKeys, visitedKeys, mediaItems, fetchNext](bool ok, const QString &error, const QJsonArray &children) {
                if (requestSerial != m_childrenRequestSerial)
                    return;

                if (ok) {
                    for (const auto &value : children) {
                        QJsonObject child = normalizeQueueItem(value.toObject());
                        if (isPhotoCollectionQueueItem(child)) {
                            const QString childKey = itemRatingKey(child);
                            if (!childKey.isEmpty() && !visitedKeys->contains(childKey))
                                pendingKeys->append(childKey);
                            continue;
                        }

                        if (isPlayableQueueItem(child))
                            mediaItems->append(child);
                    }
                } else {
                    showToastMessage(error.isEmpty() ? QStringLiteral("Could not load photo album") : QStringLiteral("Could not load photo album: %1").arg(error));
                }

                (*fetchNext)();
            });
            return;
        }

        m_childrenCache[ratingKey] = *mediaItems;
        setChildrenJson(QString::fromUtf8(QJsonDocument(*mediaItems).toJson(QJsonDocument::Compact)));
    };

    (*fetchNext)();
}

void AppContext::showPersonDetail(const QVariantMap &person) {
    if (m_authToken.isEmpty() || m_serverUrl.isEmpty()) return;

    QJsonObject fallback = QJsonObject::fromVariantMap(person);
    setPersonDetailJson(QString::fromUtf8(QJsonDocument(fallback).toJson(QJsonDocument::Compact)));
    setPersonMediaJson("[]");

    const QString subtype = person.value("item_subtype").toString();
    QString ratingKey = person.value("rating_key").toString();
    if (ratingKey.isEmpty())
        ratingKey = person.value("ratingKey").toString();

    if (subtype == "artist" && !ratingKey.isEmpty()) {
        m_client->fetchItemDetails(m_nam, m_serverUrl, m_authToken, ratingKey, [this](bool ok, const QString &, const QJsonArray &metadata) {
            if (ok && !metadata.isEmpty())
                setPersonDetailJson(QString::fromUtf8(QJsonDocument(metadata.first().toObject()).toJson(QJsonDocument::Compact)));
        });
        auto fetchFallback = std::make_shared<std::function<void()>>();
        *fetchFallback = [this, ratingKey]() {
            auto artistItems = std::make_shared<QJsonArray>();
            auto maybePublish = std::make_shared<int>(0);
            auto publish = [this, artistItems, maybePublish]() {
                ++(*maybePublish);
                if (*maybePublish == 2)
                    setPersonMediaJson(QString::fromUtf8(QJsonDocument(*artistItems).toJson(QJsonDocument::Compact)));
            };
            m_client->fetchChildren(m_nam, m_serverUrl, m_authToken, ratingKey, [artistItems, publish](bool ok, const QString &, const QJsonArray &children) {
                if (ok) {
                    for (const auto &value : children)
                        artistItems->append(value);
                }
                publish();
            });
            m_client->fetchAllLeaves(m_nam, m_serverUrl, m_authToken, ratingKey, [artistItems, publish](bool ok, const QString &, const QJsonArray &leaves) {
                if (ok) {
                    QSet<QString> seenKeys;
                    for (const auto &value : *artistItems)
                        seenKeys.insert(itemRatingKey(value.toObject()));
                    QMap<QString, QJsonObject> releaseStubs;
                    QMap<QString, int> releaseCounts;
                    for (const auto &value : leaves) {
                        QJsonObject item = normalizeMediaLikeItem(value.toObject());
                        const QString key = itemRatingKey(item);
                        const QString parentKey = item["parent_rating_key"].toString();
                        const QString parentTitle = item["parent_title"].toString();
                        if (!parentKey.isEmpty() && !parentTitle.isEmpty() && !seenKeys.contains(parentKey)) {
                            if (!releaseStubs.contains(parentKey)) {
                                QJsonObject release;
                                release["rating_key"] = parentKey;
                                release["title"] = parentTitle;
                                release["item_kind"] = QStringLiteral("collection");
                                release["item_subtype"] = QStringLiteral("album");
                                release["media_type"] = QStringLiteral("album");
                                release["type"] = QStringLiteral("album");
                                if (!item["parent_thumb"].toString().isEmpty())
                                    release["thumb"] = item["parent_thumb"].toString();
                                else if (!item["thumb"].toString().isEmpty())
                                    release["thumb"] = item["thumb"].toString();
                                if (!item["parentYear"].toString().isEmpty())
                                    release["year"] = item["parentYear"];
                                releaseStubs[parentKey] = release;
                            }
                            releaseCounts[parentKey] += 1;
                        }
                        if (isPlayableQueueItem(item) && !key.isEmpty() && !seenKeys.contains(key)) {
                            seenKeys.insert(key);
                            artistItems->append(item);
                        }
                    }
                    for (auto it = releaseStubs.begin(); it != releaseStubs.end(); ++it) {
                        QJsonObject release = it.value();
                        release["leafCount"] = releaseCounts.value(it.key());
                        artistItems->append(release);
                        seenKeys.insert(it.key());
                    }
                }
                publish();
            });
        };
        m_client->fetchMetadataTree(m_nam, m_serverUrl, m_authToken, ratingKey, [this, fetchFallback](bool ok, const QString &, const QJsonObject &tree) {
            if (!ok) {
                (*fetchFallback)();
                return;
            }

            QJsonArray releases;
            QJsonArray leaves;
            QSet<QString> seenReleaseKeys;
            QSet<QString> seenLeafKeys;
            collectArtistTreeMedia(tree, &releases, &leaves, &seenReleaseKeys, &seenLeafKeys);
            if (releases.isEmpty() && leaves.isEmpty()) {
                (*fetchFallback)();
                return;
            }

            QJsonArray artistItems;
            for (const auto &value : releases)
                artistItems.append(value);
            for (const auto &value : leaves)
                artistItems.append(value);
            setPersonMediaJson(QString::fromUtf8(QJsonDocument(artistItems).toJson(QJsonDocument::Compact)));
        });
        return;
    }

    QString personId = person.value("id").toString();
    if (personId.isEmpty())
        personId = person.value("tagKey").toString();
    if (personId.isEmpty())
        personId = person.value("tag_key").toString();
    if (personId.isEmpty()) {
        const QString filter = person.value("filter").toString();
        const int pos = filter.indexOf('=');
        if (pos >= 0)
            personId = filter.mid(pos + 1);
    }
    if (personId.isEmpty()) {
        const QString key = person.value("key").toString();
        if (!key.isEmpty()) {
            const int eq = key.indexOf('=');
            if (eq >= 0) {
                personId = key.mid(eq + 1);
            } else {
                const int lastSlash = key.lastIndexOf('/');
                if (lastSlash >= 0) {
                    const QString last = key.mid(lastSlash + 1);
                    bool ok = false;
                    last.toInt(&ok);
                    if (ok)
                        personId = last;
                }
            }
        }
    }
    if (personId.isEmpty())
        return;

    m_client->fetchPersonDetails(m_nam, m_serverUrl, m_authToken, personId, [this](bool ok, const QString &, const QJsonArray &people) {
        if (ok && !people.isEmpty()) {
            const QString payload = QString::fromUtf8(QJsonDocument(people.first().toObject()).toJson(QJsonDocument::Compact));
            setPersonDetailJson(payload);
        }
    });

    const QString mediaKey = person.value("key").toString();
    if (!mediaKey.isEmpty() && (mediaKey.startsWith('/') || mediaKey.startsWith("http"))) {
        m_client->fetchSectionContentsByKey(m_nam, m_serverUrl, m_authToken, mediaKey, [this](bool ok, const QString &, const QJsonArray &items) {
            if (ok)
                setPersonMediaJson(QString::fromUtf8(QJsonDocument(items).toJson(QJsonDocument::Compact)));
        });
    } else {
        m_client->fetchPersonMedia(m_nam, m_serverUrl, m_authToken, personId, [this](bool ok, const QString &, const QJsonArray &media) {
            if (ok) {
                setPersonMediaJson(QString::fromUtf8(QJsonDocument(media).toJson(QJsonDocument::Compact)));
            }
        });
    }
}

QString AppContext::childrenDataJson(const QString &key) const {
    if (m_childrenCache.contains(key))
        return QString::fromUtf8(QJsonDocument(m_childrenCache[key]).toJson(QJsonDocument::Compact));
    return "[]";
}

QString AppContext::sectionDataJson(const QString &sectionKey) const {
    if (m_sectionCache.contains(sectionKey))
        return QString::fromUtf8(QJsonDocument(m_sectionCache[sectionKey]).toJson(QJsonDocument::Compact));
    return "[]";
}

void AppContext::refreshSections() {
    if (m_authToken.isEmpty() || m_serverUrl.isEmpty()) return;
    m_client->fetchLibrarySections(m_nam, m_serverUrl, m_authToken, [this](bool ok, const QString &, const QJsonArray &sections) {
        if (ok) {
            setSectionsJson(QString::fromUtf8(QJsonDocument(sections).toJson(QJsonDocument::Compact)));
            setNavigationItemsJson(QString::fromUtf8(QJsonDocument(navigationItemsFromSections(sections)).toJson(QJsonDocument::Compact)));

            m_client->fetchMediaProviders(m_nam, m_serverUrl, m_authToken, [this, sections](bool providersOk, const QString &error, const QJsonArray &providers) {
                if (!providersOk) {
                    qWarning("Failed to fetch media providers: %s", qPrintable(error));
                    return;
                }
                setNavigationItemsJson(QString::fromUtf8(QJsonDocument(navigationItemsFromMediaProviders(providers, sections)).toJson(QJsonDocument::Compact)));
            });
        }
    });
}

void AppContext::fetchServers() {
    if (m_authToken.isEmpty()) return;
    m_client->fetchResources(m_nam, m_authToken, [this](bool ok, const QString &, const QVector<MediaServer> &servers) {
        if (ok) {
            setAvailableServers(servers);
        }
    });
}

void AppContext::connectServerUrl(const QString &serverUrl) {
    const QString url = serverUrl.trimmed();
    if (url.isEmpty())
        return;

    MediaServer server;
    const bool knownServer = findAvailableServerByUrl(url, &server);

    m_hubAttemptedServerUrls.clear();
    applyServerConnection(url, knownServer ? server.name : QString{}, !knownServer);
    refreshHubs();
}

void AppContext::connectDiscoveredServer(const QString &serverUrl, const QString &serverName) {
    const QString url = serverUrl.trimmed();
    if (url.isEmpty())
        return;

    m_hubAttemptedServerUrls.clear();
    applyServerConnection(url, serverName, false);
    refreshHubs();
}

void AppContext::selectHub(int hubIndex) {
    if (hubIndex >= 0 && hubIndex < static_cast<int>(m_hubs.size())) {
        const HubInfo hub = m_hubs[hubIndex];
        QJsonObject obj = hub.toJson();
        setCurrentHubJson(QString::fromUtf8(QJsonDocument(obj).toJson(QJsonDocument::Compact)));

        if (!hub.key.isEmpty()) {
            m_client->fetchHub(m_nam, m_serverUrl, m_authToken, hub.key, [this, hubIndex, fallbackTitle = hub.title](bool ok, const QString &error, const HubInfo &fullHub) {
                if (!ok) {
                    qWarning("Failed to fetch hub page: %s", qPrintable(error));
                    return;
                }

                HubInfo displayHub = fullHub;
                if (displayHub.title == "Untitled")
                    displayHub.title = fallbackTitle;
                if (hubIndex < 0 || hubIndex >= static_cast<int>(m_hubs.size())) {
                    setCurrentHubJson(QString::fromUtf8(QJsonDocument(displayHub.toJson()).toJson(QJsonDocument::Compact)));
                    return;
                }
                if (displayHub.key.isEmpty())
                    displayHub.key = m_hubs[hubIndex].key;
                if (displayHub.hubType.isEmpty())
                    displayHub.hubType = m_hubs[hubIndex].hubType;

                QJsonObject fullObj = displayHub.toJson();
                setCurrentHubJson(QString::fromUtf8(QJsonDocument(fullObj).toJson(QJsonDocument::Compact)));
            });
        }
    }
}

void AppContext::autoSelectServer(const QVector<MediaServer> &servers) {
    if (!servers.isEmpty()) {
        applyServerConnection(servers.first().uri, servers.first().name, false);
    }
}

void AppContext::setAvailableServers(const QVector<MediaServer> &servers) {
    m_availableServers = servers;
    setServersJson(serversToJson(servers));
}

bool AppContext::selectSavedOrFallbackServer(const QVector<MediaServer> &servers) {
    if (servers.isEmpty())
        return false;

    if (!m_serverUrl.isEmpty()) {
        for (const auto &server : servers) {
            if (server.uri == m_serverUrl) {
                applyServerConnection(server.uri, server.name, false);
                return false;
            }
        }

        if (m_manualServerUrl)
            return false;

        if (!m_serverName.isEmpty()) {
            for (const auto &server : servers) {
                if (server.name == m_serverName) {
                    qWarning("Saved Plex server URL is not in the current resource list; using another connection for %s", qPrintable(server.name));
                    applyServerConnection(server.uri, server.name, false);
                    return true;
                }
            }
        }
    }

    qWarning("Selecting first available Plex server connection: %s", qPrintable(servers.first().uri));
    applyServerConnection(servers.first().uri, servers.first().name, false);
    return true;
}

bool AppContext::selectFallbackServer() {
    if (m_manualServerUrl)
        return false;

    if (m_availableServers.isEmpty())
        return false;

    if (!m_serverName.isEmpty()) {
        for (const auto &server : m_availableServers) {
            if (server.name == m_serverName && !m_hubAttemptedServerUrls.contains(server.uri)) {
                applyServerConnection(server.uri, server.name, false);
                return true;
            }
        }
    }

    for (const auto &server : m_availableServers) {
        if (!m_hubAttemptedServerUrls.contains(server.uri)) {
            applyServerConnection(server.uri, server.name, false);
            return true;
        }
    }

    return false;
}

void AppContext::setPlaybackStreamUrl(const QString &v) {
    if (m_playbackStreamUrl != v) {
        m_playbackStreamUrl = v;
        emit playbackStreamUrlChanged();
    }
}

void AppContext::setPlaybackItemJson(const QString &v) {
    if (m_playbackItemJson != v) { m_playbackItemJson = v; emit playbackItemJsonChanged(); }
}

void AppContext::setSearchResultsJson(const QString &v) {
    if (m_searchResultsJson != v) { m_searchResultsJson = v; emit searchResultsJsonChanged(); }
}

void AppContext::setResumeOffsetMs(qint64 v) {
    if (m_resumeOffsetMs != v) { m_resumeOffsetMs = v; emit resumeOffsetMsChanged(); }
}

void AppContext::setPlaybackResumePending(bool v) {
    if (m_playbackResumePending != v) { m_playbackResumePending = v; emit playbackResumePendingChanged(); }
}

void AppContext::setPlayQueueJson(const QString &v) {
    if (m_playQueueJson != v) { m_playQueueJson = v; emit playQueueJsonChanged(); }
}

void AppContext::setPlayQueueIndexValue(int v) {
    if (m_playQueueIndex != v) {
        m_playQueueIndex = v;
        emit playQueueIndexChanged();
    }
}

QString AppContext::streamUrlForPartKey(const QString &partKey) const {
    if (partKey.isEmpty())
        return {};

    QString base = m_serverUrl;
    while (base.endsWith('/')) base.chop(1);

    QUrl url(base + partKey);
    QUrlQuery query(url);
    query.addQueryItem("X-Plex-Token", m_authToken);
    if (partKey.startsWith(QStringLiteral("/livetv/sessions/"))) {
        query.addQueryItem(QStringLiteral("X-Plex-Product"), QString::fromLatin1(PlexClient::PRODUCT));
        query.addQueryItem(QStringLiteral("X-Plex-Version"), QString::fromLatin1(PlexClient::VERSION));
        query.addQueryItem(QStringLiteral("X-Plex-Client-Identifier"), QString::fromLatin1(PlexClient::CLIENT_ID));
        query.addQueryItem(QStringLiteral("X-Plex-Platform"), QString::fromLatin1(PlexClient::PLATFORM));
        query.addQueryItem(QStringLiteral("X-Plex-Device"), QString::fromLatin1(PlexClient::DEVICE));
        query.addQueryItem(QStringLiteral("X-Plex-Model"), QStringLiteral("standalone"));
        query.addQueryItem(QStringLiteral("X-Plex-Features"), QStringLiteral("external-media,indirect-media,hub-style-list"));
        query.addQueryItem(QStringLiteral("X-Plex-Language"), QStringLiteral("en"));
        if (!m_playbackSessionId.isEmpty())
            query.addQueryItem(QStringLiteral("X-Plex-Playback-Session-Id"), m_playbackSessionId);
        const QString sessionIdentifier = liveTvSessionIdentifierFromPartKey(partKey);
        if (!sessionIdentifier.isEmpty())
            query.addQueryItem(QStringLiteral("X-Plex-Session-Identifier"), sessionIdentifier);
    }
    url.setQuery(query);
    return url.toString();
}

QString AppContext::streamUrlForLiveTvItem(const QJsonObject &item) const {
    QString path = item[QStringLiteral("key")].toString();
    const QString partKey = firstPartKey(item);
    if (!path.startsWith(QStringLiteral("/livetv/sessions/")))
        path = liveTvSessionPathFromPartKey(partKey);
    if (path.isEmpty())
        return {};

    QString base = m_serverUrl;
    while (base.endsWith('/')) base.chop(1);

    QUrl url(base + QStringLiteral("/video/:/transcode/universal/start.m3u8"));
    QUrlQuery query;
    query.addQueryItem(QStringLiteral("path"), path);
    query.addQueryItem(QStringLiteral("mediaIndex"), QStringLiteral("0"));
    query.addQueryItem(QStringLiteral("partIndex"), QStringLiteral("0"));
    query.addQueryItem(QStringLiteral("offset"), QStringLiteral("0"));
    query.addQueryItem(QStringLiteral("copyts"), QStringLiteral("1"));
    query.addQueryItem(QStringLiteral("protocol"), QStringLiteral("hls"));
    query.addQueryItem(QStringLiteral("directPlay"), QStringLiteral("0"));
    query.addQueryItem(QStringLiteral("directStream"), QStringLiteral("1"));
    query.addQueryItem(QStringLiteral("subtitles"), QStringLiteral("none"));
    if (!m_transcodeSessionId.isEmpty())
        query.addQueryItem(QStringLiteral("session"), m_transcodeSessionId);
    if (!m_playbackSessionId.isEmpty())
        query.addQueryItem(QStringLiteral("X-Plex-Playback-Session-Id"), m_playbackSessionId);
    const QString sessionIdentifier = liveTvSessionIdentifierFromPartKey(partKey);
    if (!sessionIdentifier.isEmpty())
        query.addQueryItem(QStringLiteral("X-Plex-Session-Identifier"), sessionIdentifier);
    query.addQueryItem(QStringLiteral("X-Plex-Product"), QString::fromLatin1(PlexClient::PRODUCT));
    query.addQueryItem(QStringLiteral("X-Plex-Version"), QString::fromLatin1(PlexClient::VERSION));
    query.addQueryItem(QStringLiteral("X-Plex-Client-Identifier"), QString::fromLatin1(PlexClient::CLIENT_ID));
    query.addQueryItem(QStringLiteral("X-Plex-Platform"), QStringLiteral("Chrome"));
    query.addQueryItem(QStringLiteral("X-Plex-Device"), QString::fromLatin1(PlexClient::DEVICE));
    query.addQueryItem(QStringLiteral("X-Plex-Token"), m_authToken);
    url.setQuery(query);

    qWarning().noquote() << "LIVE_TV_TRANSCODE_PATH" << path;
    qWarning().noquote() << "LIVE_TV_TRANSCODE_SESSION" << m_transcodeSessionId;
    return url.toString();
}

QJsonArray AppContext::qualityOptionsForItem(const QJsonObject &item) const {
    QJsonArray options;
    const QJsonArray media = item["Media"].toArray();
    if (media.isEmpty())
        return options;

    const QJsonObject firstMedia = media.first().toObject();
    const int originalBitrate = firstMedia["bitrate"].toInt();
    const QString resolution = firstMedia["videoResolution"].toString();
    const QString label = QStringLiteral("Original%1%2")
        .arg(originalBitrate > 0 ? QStringLiteral(" (%1 Mbps").arg(QString::number(originalBitrate / 1000.0, 'f', 1)) : QString())
        .arg(originalBitrate > 0 ? (resolution.isEmpty() ? QStringLiteral(")") : QStringLiteral(", %1)").arg(resolution)) : QString());

    QJsonObject original;
    original["id"] = QStringLiteral("original");
    original["label"] = label;
    original["bitrate"] = originalBitrate;
    original["resolution"] = resolution;
    options.append(original);

    const QList<QPair<QString, int>> presets = {
        {QStringLiteral("20 Mbps, 1080p"), 20000},
        {QStringLiteral("12 Mbps, 1080p"), 12000},
        {QStringLiteral("8 Mbps, 1080p"), 8000},
        {QStringLiteral("4 Mbps, 720p"), 4000},
        {QStringLiteral("2 Mbps, 720p"), 2000},
        {QStringLiteral("1.5 Mbps, 480p"), 1500},
        {QStringLiteral("720 Kbps, 360p"), 720}
    };
    const QHash<QString, QString> resLookup = {
        {QStringLiteral("1080p"), QStringLiteral("1920x1080")},
        {QStringLiteral("720p"), QStringLiteral("1280x720")},
        {QStringLiteral("480p"), QStringLiteral("720x480")},
        {QStringLiteral("360p"), QStringLiteral("640x360")}
    };

    for (const auto &preset : presets) {
        if (originalBitrate > 0 && preset.second >= originalBitrate)
            continue;
        QJsonObject option;
        option["id"] = QStringLiteral("transcode:%1").arg(preset.second);
        option["label"] = preset.first;
        option["bitrate"] = preset.second;
        option["resolution"] = preset.first.section(',', 1).trimmed();
        option["videoResolution"] = resLookup.value(preset.first.section(',', 1).trimmed(), QStringLiteral("640x360"));
        options.append(option);
    }

    return options;
}

QString AppContext::streamUrlForPlaybackItem(const QJsonObject &item, const QString &quality) const {
    const QJsonArray media = item["Media"].toArray();
    if (media.isEmpty())
        return {};

    const QJsonObject firstMedia = media.first().toObject();
    const QJsonArray parts = firstMedia["Part"].toArray();
    if (parts.isEmpty())
        return {};

    if (item[QStringLiteral("key")].toString().startsWith(QStringLiteral("/livetv/sessions/"))
        || firstPartKey(item).startsWith(QStringLiteral("/livetv/sessions/"))) {
        qCInfo(faunPlaybackLog) << "Playback stream URL using Live TV transcode"
                 << "quality" << quality
                 << "itemKey" << item[QStringLiteral("key")].toString()
                 << "partKey" << firstPartKey(item);
        return streamUrlForLiveTvItem(item);
    }

    if (quality == "original" || quality.isEmpty()) {
        const QString partKey = parts.first().toObject()["key"].toString();
        qCInfo(faunPlaybackLog) << "Playback stream URL using original"
                 << "partKey" << partKey
                 << "audioStreamID" << m_playbackAudioStreamId
                 << "subtitleStreamID" << m_playbackSubtitleStreamId;
        return streamUrlForPartKey(partKey);
    }

    if (!quality.startsWith(QStringLiteral("transcode:")))
        return {};

    const int bitrate = quality.mid(QStringLiteral("transcode:").size()).toInt();
    if (bitrate <= 0)
        return {};

    const QString itemKey = item["key"].toString();
    if (itemKey.isEmpty())
        return {};

    QString videoResolution;
    for (const auto &opt : qualityOptionsForItem(item)) {
        const QJsonObject o = opt.toObject();
        if (o[QStringLiteral("id")].toString() == quality) {
            videoResolution = o[QStringLiteral("videoResolution")].toString();
            break;
        }
    }
    if (videoResolution.isEmpty()) {
        videoResolution = bitrate >= 8000 ? QStringLiteral("1920x1080")
            : bitrate >= 4000 ? QStringLiteral("1280x720")
            : bitrate >= 1500 ? QStringLiteral("720x480")
            : QStringLiteral("640x360");
    }

    QString base = m_serverUrl;
    while (base.endsWith('/')) base.chop(1);

    QUrl url(base + QStringLiteral("/video/:/transcode/universal/start.m3u8"));
    QUrlQuery query;
    query.addQueryItem(QStringLiteral("path"), itemKey);
    query.addQueryItem(QStringLiteral("mediaIndex"), QStringLiteral("0"));
    query.addQueryItem(QStringLiteral("offset"), QStringLiteral("0"));
    query.addQueryItem(QStringLiteral("copyts"), QStringLiteral("1"));
    query.addQueryItem(QStringLiteral("videoResolution"), videoResolution);
    query.addQueryItem(QStringLiteral("maxVideoBitrate"), QString::number(bitrate));
    if (!m_playbackAudioStreamId.isEmpty())
        query.addQueryItem(QStringLiteral("audioStreamID"), m_playbackAudioStreamId);
    if (!m_playbackSubtitleStreamId.isEmpty())
        query.addQueryItem(QStringLiteral("subtitleStreamID"), m_playbackSubtitleStreamId);
    query.addQueryItem(QStringLiteral("subtitles"), m_playbackSubtitleStreamId == QStringLiteral("0") ? QStringLiteral("none") : QStringLiteral("auto"));
    if (!m_transcodeSessionId.isEmpty())
        query.addQueryItem(QStringLiteral("session"), m_transcodeSessionId);
    query.addQueryItem(QStringLiteral("X-Plex-Platform"), QStringLiteral("Chrome"));
    query.addQueryItem(QStringLiteral("X-Plex-Token"), m_authToken);
    query.addQueryItem(QStringLiteral("X-Plex-Client-Identifier"), PlexClient::CLIENT_ID);
    url.setQuery(query);

    qCInfo(faunPlaybackLog) << "Playback stream URL using transcode"
             << "quality" << quality
             << "path" << itemKey
             << "audioStreamID" << m_playbackAudioStreamId
             << "subtitleStreamID" << m_playbackSubtitleStreamId
             << "subtitles" << (m_playbackSubtitleStreamId == QStringLiteral("0") ? QStringLiteral("none") : QStringLiteral("auto"))
             << "session" << m_transcodeSessionId;

    return url.toString();
}

QString AppContext::currentPlaybackPartId() const {
    const QJsonArray media = m_currentPlaybackItem["Media"].toArray();
    if (media.isEmpty())
        return {};
    const QJsonArray parts = media.first().toObject()["Part"].toArray();
    if (parts.isEmpty())
        return {};
    return jsonIdString(parts.first().toObject()["id"]);
}

void AppContext::reloadCurrentPlaybackStream() {
    if (m_playbackQuality.startsWith(QStringLiteral("transcode:")))
        m_transcodeSessionId = generateTranscodeSessionId();
    const QString streamUrl = streamUrlForPlaybackItem(m_currentPlaybackItem, m_playbackQuality);
    if (streamUrl.isEmpty())
        return;
    setPlaybackStreamUrl("");
    setPlaybackStreamUrl(streamUrl);
}

void AppContext::preparePlayback(const QString &ratingKey, bool resumeFromOffset) {
    if (m_authToken.isEmpty() || m_serverUrl.isEmpty()) return;
    setPlaybackStreamUrl("");
    m_suppressResume = !resumeFromOffset;
    if (!resumeFromOffset)
        setResumeOffsetMs(0);
    const quint64 requestSerial = ++m_playbackRequestSerial;

    m_client->fetchItemDetails(m_nam, m_serverUrl, m_authToken, ratingKey, [this, ratingKey, requestSerial](bool ok, const QString &error, const QJsonArray &metadata) {
        if (requestSerial != m_playbackRequestSerial)
            return;
        if (!ok || metadata.isEmpty()) {
            showToastMessage(error.isEmpty() ? QStringLiteral("Could not start playback") : QStringLiteral("Could not start playback: %1").arg(error));
            return;
        }

        QJsonObject item = normalizeQueueItem(metadata.first().toObject());
        const QString parentKey = item["parent_rating_key"].toString();
        const QString subtype = itemSubtype(item);

        if (subtype == "artist") {
            m_suppressResume = true;
            setResumeOffsetMs(0);
            prepareArtistPlayback(ratingKey);
            return;
        }

        if (item["item_kind"].toString().toLower() == QStringLiteral("playlist") || subtype == "playlist") {
            m_suppressResume = true;
            setResumeOffsetMs(0);
            preparePlaylistPlayback(ratingKey);
            return;
        }

        if (isCollectionQueueItem(item)) {
            m_suppressResume = true;
            setResumeOffsetMs(0);
            prepareCollectionPlaybackFromItem(ratingKey);
            return;
        }

        if (isPlayableQueueItem(item) && !parentKey.isEmpty()) {
            m_client->fetchChildren(m_nam, m_serverUrl, m_authToken, parentKey, [this, item, subtype, requestSerial](bool childrenOk, const QString &, const QJsonArray &children) {
                if (requestSerial != m_playbackRequestSerial)
                    return;

                QJsonArray queue;
                int selectedIndex = -1;
                const QString selectedKey = itemRatingKey(item);

                if (childrenOk) {
                    for (const auto &value : children) {
                        QJsonObject child = normalizeQueueItem(value.toObject());
                        if (!isPlayableQueueItem(child))
                            continue;
                        if (!subtype.isEmpty() && itemSubtype(child) != subtype)
                            continue;
                        if (itemRatingKey(child) == selectedKey)
                            selectedIndex = queue.size();
                        queue.append(child);
                    }
                }

                if (selectedIndex < 0) {
                    queue = QJsonArray{item};
                    selectedIndex = 0;
                }
                setQueueAndPlay(queue, selectedIndex);
            });
            return;
        }

        setQueueAndPlay(QJsonArray{item}, 0);
    });
}

void AppContext::prepareCollectionPlayback(const QString &ratingKey) {
    if (m_authToken.isEmpty() || m_serverUrl.isEmpty() || ratingKey.isEmpty())
        return;

    prepareCollectionPlaybackFromItem(ratingKey);
}

void AppContext::prepareArtistPlayback(const QString &artistKey) {
    if (m_authToken.isEmpty() || m_serverUrl.isEmpty() || artistKey.isEmpty())
        return;

    m_suppressResume = true;
    setResumeOffsetMs(0);
    setPlaybackStreamUrl("");
    const quint64 requestSerial = ++m_playbackRequestSerial;

    auto fallback = [this, artistKey, requestSerial]() {
        m_client->fetchAllLeaves(m_nam, m_serverUrl, m_authToken, artistKey, [this, artistKey, requestSerial](bool ok, const QString &, const QJsonArray &leaves) {
            if (requestSerial != m_playbackRequestSerial)
                return;

            QJsonArray queue;
            if (ok) {
                for (const auto &value : leaves) {
                    QJsonObject item = normalizeMediaLikeItem(value.toObject());
                    if (isPlayableQueueItem(item))
                        queue.append(item);
                }
            }

            if (!queue.isEmpty()) {
                setQueueAndPlay(queue, 0);
                return;
            }

            prepareCollectionPlaybackFromItem(artistKey);
        });
    };

    m_client->fetchMetadataTree(m_nam, m_serverUrl, m_authToken, artistKey, [this, requestSerial, fallback](bool ok, const QString &, const QJsonObject &tree) {
        if (requestSerial != m_playbackRequestSerial)
            return;

        if (!ok) {
            fallback();
            return;
        }

        QJsonArray releases;
        QJsonArray queue;
        QSet<QString> seenReleaseKeys;
        QSet<QString> seenLeafKeys;
        collectArtistTreeMedia(tree, &releases, &queue, &seenReleaseKeys, &seenLeafKeys);
        if (queue.isEmpty()) {
            fallback();
            return;
        }

        setQueueAndPlay(queue, 0);
    });
}

void AppContext::preparePlaylistPlayback(const QString &playlistKey) {
    if (m_authToken.isEmpty() || m_serverUrl.isEmpty() || playlistKey.isEmpty())
        return;

    m_suppressResume = true;
    setResumeOffsetMs(0);
    setPlaybackStreamUrl("");
    const quint64 requestSerial = ++m_playbackRequestSerial;

    m_client->fetchPlaylistItems(m_nam, m_serverUrl, m_authToken, playlistKey, [this, requestSerial](bool ok, const QString &error, const QJsonArray &items) {
        if (requestSerial != m_playbackRequestSerial)
            return;

        QJsonArray queue;
        if (ok) {
            for (const auto &value : items) {
                QJsonObject item = normalizeQueueItem(value.toObject());
                if (isPlayableQueueItem(item))
                    queue.append(item);
            }
        }

        if (!queue.isEmpty())
            setQueueAndPlay(queue, 0);
        else {
            clearPlayQueue();
            showToastMessage(ok ? QStringLiteral("No playable items found in playlist") : QStringLiteral("Could not start playlist: %1").arg(error));
        }
    });
}

void AppContext::prepareFolderPlayback(const QString &contentKey) {
    if (m_authToken.isEmpty() || m_serverUrl.isEmpty() || contentKey.isEmpty())
        return;

    m_suppressResume = true;
    setResumeOffsetMs(0);
    setPlaybackStreamUrl("");
    const quint64 requestSerial = ++m_playbackRequestSerial;

    m_client->fetchSectionContentsByKey(m_nam, m_serverUrl, m_authToken, contentKey, [this, requestSerial](bool ok, const QString &error, const QJsonArray &items) {
        if (requestSerial != m_playbackRequestSerial)
            return;

        QJsonArray queue;
        if (ok) {
            for (const auto &value : items) {
                QJsonObject item = normalizeQueueItem(value.toObject());
                if (isPlayableQueueItem(item))
                    queue.append(item);
            }
        }

        if (!queue.isEmpty())
            setQueueAndPlay(queue, 0);
        else {
            clearPlayQueue();
            showToastMessage(ok ? QStringLiteral("No playable items found in folder") : QStringLiteral("Could not start folder playback: %1").arg(error));
        }
    });
}

void AppContext::prepareCollectionPlaybackFromItem(const QString &ratingKey) {
    if (m_authToken.isEmpty() || m_serverUrl.isEmpty() || ratingKey.isEmpty())
        return;

    m_suppressResume = true;
    setResumeOffsetMs(0);

    setPlaybackStreamUrl("");
    const quint64 requestSerial = ++m_playbackRequestSerial;

    auto pendingKeys = std::make_shared<QStringList>();
    auto visitedKeys = std::make_shared<QSet<QString>>();
    auto queue = std::make_shared<QJsonArray>();
    auto fetchNext = std::make_shared<std::function<void()>>();

    pendingKeys->append(ratingKey);

    *fetchNext = [this, requestSerial, pendingKeys, visitedKeys, queue, fetchNext]() {
        if (requestSerial != m_playbackRequestSerial)
            return;

        while (!pendingKeys->isEmpty()) {
            const QString nextKey = pendingKeys->takeFirst();
            if (nextKey.isEmpty() || visitedKeys->contains(nextKey))
                continue;

            visitedKeys->insert(nextKey);
            m_client->fetchChildren(m_nam, m_serverUrl, m_authToken, nextKey, [this, requestSerial, pendingKeys, visitedKeys, queue, fetchNext](bool ok, const QString &error, const QJsonArray &children) {
                if (requestSerial != m_playbackRequestSerial)
                    return;

                if (ok) {
                    for (const auto &value : children) {
                        QJsonObject child = normalizeQueueItem(value.toObject());
                        if (isCollectionQueueItem(child)) {
                            const QString childKey = itemRatingKey(child);
                            if (!childKey.isEmpty() && !visitedKeys->contains(childKey))
                                pendingKeys->append(childKey);
                            continue;
                        }

                        if (isPlayableQueueItem(child))
                            queue->append(child);
                    }
                } else {
                    showToastMessage(error.isEmpty() ? QStringLiteral("Could not load collection items") : QStringLiteral("Could not load collection items: %1").arg(error));
                }

                (*fetchNext)();
            });
            return;
        }

        if (!queue->isEmpty()) {
            setQueueAndPlay(*queue, 0);
            return;
        }

        clearPlayQueue();
        showToastMessage(QStringLiteral("No playable items found"));
    };

    (*fetchNext)();
}

void AppContext::preparePlaybackFromItems(const QString &ratingKey, const QVariant &items) {
    m_suppressResume = true;
    setResumeOffsetMs(0);
    QJsonArray candidates;
    if (items.typeId() == QMetaType::QString) {
        candidates = QJsonDocument::fromJson(items.toString().toUtf8()).array();
    } else {
        candidates = QJsonValue::fromVariant(items).toArray();
    }
    if (ratingKey.isEmpty() || candidates.isEmpty()) {
        preparePlayback(ratingKey);
        return;
    }

    QJsonArray queue;
    int selectedIndex = -1;

    for (const auto &value : candidates) {
        QJsonObject item = normalizeQueueItem(value.toObject());
        if (!isPlayableQueueItem(item))
            continue;
        if (itemRatingKey(item) == ratingKey)
            selectedIndex = queue.size();
        queue.append(item);
    }

    if (selectedIndex < 0) {
        preparePlayback(ratingKey);
        return;
    }

    ++m_playbackRequestSerial;
    setPlaybackStreamUrl("");
    setQueueAndPlay(queue, selectedIndex);
}

void AppContext::setQueueAndPlay(const QJsonArray &queue, int index) {
    QJsonArray normalizedQueue;
    for (const auto &value : queue)
        normalizedQueue.append(normalizeQueueItem(value.toObject()));

    m_playQueue = normalizedQueue;
    setPlayQueueJson(QString::fromUtf8(QJsonDocument(normalizedQueue).toJson(QJsonDocument::Compact)));
    emit playQueueIndexChanged();
    loadQueueItem(index);
}

void AppContext::loadQueueItem(int index) {
    if (index < 0 || index >= m_playQueue.size())
        return;

    const QJsonObject queueItem = normalizeQueueItem(m_playQueue.at(index).toObject());
    const QString ratingKey = itemRatingKey(queueItem);
    if (ratingKey.isEmpty())
        return;

    const quint64 requestSerial = ++m_playbackRequestSerial;
    setPlayQueueIndexValue(index);
    setPlaybackStreamUrl("");

    m_client->fetchItemDetails(m_nam, m_serverUrl, m_authToken, ratingKey, [this, requestSerial](bool ok, const QString &error, const QJsonArray &metadata) {
        if (requestSerial != m_playbackRequestSerial)
            return;
        if (!ok || metadata.isEmpty()) {
            showToastMessage(error.isEmpty() ? QStringLiteral("Could not load playback item") : QStringLiteral("Could not load playback item: %1").arg(error));
            return;
        }

        QJsonObject item = metadata.first().toObject();
        m_currentPlaybackItem = item;
        setResumeOffsetMs(0);
        if (!m_suppressResume) {
            const int viewOffset = item["viewOffset"].toInt();
            if (viewOffset > 0)
                setResumeOffsetMs(viewOffset);
        }
        m_suppressResume = false;
        m_playbackSessionId = generateTranscodeSessionId();
        m_playbackQuality = QStringLiteral("original");
        emit playbackQualityChanged();
        const QString selectedAudioStreamId = selectedStreamId(item, 2);
        const QString selectedSubtitleStreamId = selectedStreamId(item, 3, QStringLiteral("0"));
        qCInfo(faunPlaybackLog) << "Loaded playback item stream selection"
                 << "ratingKey" << itemRatingKey(item)
                 << "title" << item["title"].toString()
                 << "audioStreamID" << selectedAudioStreamId
                 << "subtitleStreamID" << selectedSubtitleStreamId;
        setPlaybackAudioStreamId(selectedAudioStreamId);
        setPlaybackSubtitleStreamId(selectedSubtitleStreamId);
        setPlaybackQualityOptionsJson(QString::fromUtf8(QJsonDocument(qualityOptionsForItem(item)).toJson(QJsonDocument::Compact)));
        setPlaybackItemJson(QString::fromUtf8(QJsonDocument(item).toJson(QJsonDocument::Compact)));
        {
            const QJsonArray media = item["Media"].toArray();

            QJsonArray chapters;
            if (!media.isEmpty()) {
                const QJsonObject firstMedia = media.first().toObject();

                const QJsonArray parts = firstMedia["Part"].toArray();

                if (!parts.isEmpty()) {
                    const QJsonObject firstPart = parts.first().toObject();

                    const QJsonArray plexChapters = firstPart["Chapter"].toArray();

                    for (int i = 0; i < plexChapters.size(); ++i) {
                        QJsonObject ch = plexChapters.at(i).toObject();
                        QJsonObject entry;
                        entry["index"] = i;
                        entry["title"] = ch["tag"].toString(QStringLiteral("Chapter %1").arg(i + 1));
                        entry["time"] = ch["startTimeOffset"].toDouble() / 1000.0;
                        if (ch.contains("thumb"))
                            entry["thumb"] = ch["thumb"].toString();
                        chapters.append(entry);
                    }
                }
                if (chapters.isEmpty()) {
                    const QJsonArray plexChapters = firstMedia["Chapter"].toArray();
                    for (int i = 0; i < plexChapters.size(); ++i) {
                        QJsonObject ch = plexChapters.at(i).toObject();
                        QJsonObject entry;
                        entry["index"] = i;
                        entry["title"] = ch["tag"].toString(QStringLiteral("Chapter %1").arg(i + 1));
                        entry["time"] = ch["startTimeOffset"].toDouble() / 1000.0;
                        if (ch.contains("thumb"))
                            entry["thumb"] = ch["thumb"].toString();
                        chapters.append(entry);
                    }
                }
            }
            if (chapters.isEmpty()) {
                const QJsonArray plexChapters = item["Chapter"].toArray();
                for (int i = 0; i < plexChapters.size(); ++i) {
                    QJsonObject ch = plexChapters.at(i).toObject();
                    QJsonObject entry;
                    entry["index"] = i;
                    entry["title"] = ch["tag"].toString(QStringLiteral("Chapter %1").arg(i + 1));
                    entry["time"] = ch["startTimeOffset"].toDouble() / 1000.0;
                    if (ch.contains("thumb"))
                        entry["thumb"] = ch["thumb"].toString();
                    chapters.append(entry);
                }
            }
            const QString chaptersJson = QString::fromUtf8(QJsonDocument(chapters).toJson(QJsonDocument::Compact));
            if (m_playbackItemChaptersJson != chaptersJson) {
                m_playbackItemChaptersJson = chaptersJson;
                emit playbackItemChaptersJsonChanged();
            }
        }

        const QJsonArray media = item["Media"].toArray();
        if (media.isEmpty()) {
            QString thumb = item["thumb"].toString();
            if (thumb.isEmpty())
                thumb = item["art"].toString();
            if (!thumb.isEmpty()) {
                QString base = m_serverUrl;
                while (base.endsWith('/')) base.chop(1);
                QString url = base + "/photo/:/transcode?url=" + QUrl::toPercentEncoding(thumb)
                            + "&width=1920&height=1080"
                            + "&X-Plex-Token=" + QUrl::toPercentEncoding(m_authToken);
                if (m_resumeOffsetMs > 0) {
                    m_pendingResumeStreamUrl = url;
                    setPlaybackResumePending(true);
                } else {
                    setPlaybackStreamUrl(url);
                }
            }
            if (thumb.isEmpty())
                showToastMessage(QStringLiteral("No playable media found"));
            return;
        }

        const QJsonArray parts = media.first().toObject()["Part"].toArray();
        if (parts.isEmpty()) {
            showToastMessage(QStringLiteral("No playable media found"));
            return;
        }

        const QString partKey = parts.first().toObject()["key"].toString();
        const QString streamUrl = streamUrlForPartKey(partKey);
        if (!streamUrl.isEmpty()) {
            if (m_resumeOffsetMs > 0) {
                m_pendingResumeStreamUrl = streamUrl;
                setPlaybackResumePending(true);
            } else {
                setPlaybackStreamUrl(streamUrl);
            }
        } else {
            showToastMessage(QStringLiteral("Could not build playback URL"));
        }
    });
}

void AppContext::setPlaybackQualityOptionsJson(const QString &v) {
    if (m_playbackQualityOptionsJson != v) {
        m_playbackQualityOptionsJson = v;
        emit playbackQualityOptionsJsonChanged();
    }
}

void AppContext::setPlaybackAudioStreamId(const QString &v) {
    if (m_playbackAudioStreamId != v) {
        qCDebug(faunPlaybackLog) << "AppState playback audio stream id changed"
                 << "from" << m_playbackAudioStreamId
                 << "to" << v;
        m_playbackAudioStreamId = v;
        emit playbackAudioStreamIdChanged();
    }
}

void AppContext::setPlaybackSubtitleStreamId(const QString &v) {
    const QString normalized = (v.isEmpty() || v == QStringLiteral("no")) ? QStringLiteral("0") : v;
    if (m_playbackSubtitleStreamId != normalized) {
        qCDebug(faunPlaybackLog) << "AppState playback subtitle stream id changed"
                 << "from" << m_playbackSubtitleStreamId
                 << "to" << normalized
                 << "raw" << v;
        m_playbackSubtitleStreamId = normalized;
        emit playbackSubtitleStreamIdChanged();
    }
}

void AppContext::setPlaybackQuality(const QString &quality) {
    if (quality.isEmpty() || m_currentPlaybackItem.isEmpty())
        return;
    if (m_playbackQuality != quality) {
        m_playbackQuality = quality;
        emit playbackQualityChanged();
    }
    reloadCurrentPlaybackStream();
}

void AppContext::selectPlaybackAudioStream(const QString &plexStreamId, const QString &mpvTrackId, qint64 timeMs, qint64 durationMs) {
    qCDebug(faunPlaybackLog) << "Requested audio stream selection"
             << "plexStreamID" << plexStreamId
             << "mpvTrackID" << mpvTrackId
             << "quality" << m_playbackQuality
             << "timeMs" << timeMs
             << "durationMs" << durationMs;
    if (plexStreamId.isEmpty() || m_currentPlaybackItem.isEmpty()) {
        qCWarning(faunPlaybackLog) << "Ignoring audio stream selection"
                 << "missingPlexStreamID" << plexStreamId.isEmpty()
                 << "missingPlaybackItem" << m_currentPlaybackItem.isEmpty();
        return;
    }

    const QString partId = currentPlaybackPartId();
    if (partId.isEmpty()) {
        qCWarning(faunPlaybackLog) << "Audio stream selection has no part id; only updating AppState"
                 << "plexStreamID" << plexStreamId;
        setPlaybackAudioStreamId(plexStreamId);
        return;
    }

    auto applySelection = [this, partId, plexStreamId, timeMs, durationMs]() {
        if (currentPlaybackPartId() != partId) {
            qCDebug(faunPlaybackLog) << "Skipping stale audio stream selection"
                     << "expectedPartId" << partId
                     << "currentPartId" << currentPlaybackPartId();
            return;
        }
        qCInfo(faunPlaybackLog) << "Applying Plex audio stream selection"
                 << "partId" << partId
                 << "plexStreamID" << plexStreamId;
        m_client->setPartStreamSelection(m_nam, m_serverUrl, m_authToken, partId, plexStreamId, {}, [this, plexStreamId, timeMs, durationMs](bool ok, const QString &error) {
        if (!ok) {
            qCWarning(faunPlaybackLog) << "Plex audio stream selection failed"
                     << "plexStreamID" << plexStreamId
                     << "error" << error;
            return;
        }
        qCInfo(faunPlaybackLog) << "Plex audio stream selection succeeded"
                 << "plexStreamID" << plexStreamId;
        setPlaybackAudioStreamId(plexStreamId);
        reportTimeline(QStringLiteral("playing"), timeMs, durationMs);
        if (m_playbackQuality.startsWith(QStringLiteral("transcode:"))) {
            reloadCurrentPlaybackStream();
        }
        });
    };

    if (m_playbackQuality.startsWith(QStringLiteral("transcode:"))) {
        setPlaybackStreamUrl("");
        QTimer::singleShot(350, this, applySelection);
    } else {
        applySelection();
    }
}

void AppContext::selectPlaybackSubtitleStream(const QString &plexStreamId, const QString &mpvTrackId, qint64 timeMs, qint64 durationMs) {
    qCDebug(faunPlaybackLog) << "Requested subtitle stream selection"
             << "plexStreamID" << plexStreamId
             << "mpvTrackID" << mpvTrackId
             << "quality" << m_playbackQuality
             << "timeMs" << timeMs
             << "durationMs" << durationMs;
    if (m_currentPlaybackItem.isEmpty()) {
        qCWarning(faunPlaybackLog) << "Ignoring subtitle stream selection: missing playback item";
        return;
    }

    const QString subtitleId = (plexStreamId.isEmpty() || plexStreamId == QStringLiteral("no")) ? QStringLiteral("0") : plexStreamId;
    const QString partId = currentPlaybackPartId();
    if (partId.isEmpty()) {
        qCWarning(faunPlaybackLog) << "Subtitle stream selection has no part id; only updating AppState"
                 << "plexStreamID" << subtitleId;
        setPlaybackSubtitleStreamId(subtitleId);
        return;
    }

    auto applySelection = [this, partId, subtitleId, timeMs, durationMs]() {
        if (currentPlaybackPartId() != partId) {
            qCDebug(faunPlaybackLog) << "Skipping stale subtitle stream selection"
                     << "expectedPartId" << partId
                     << "currentPartId" << currentPlaybackPartId();
            return;
        }
        qCInfo(faunPlaybackLog) << "Applying Plex subtitle stream selection"
                 << "partId" << partId
                 << "plexStreamID" << subtitleId;
        m_client->setPartStreamSelection(m_nam, m_serverUrl, m_authToken, partId, {}, subtitleId, [this, subtitleId, timeMs, durationMs](bool ok, const QString &error) {
        if (!ok) {
            qCWarning(faunPlaybackLog) << "Plex subtitle stream selection failed"
                     << "plexStreamID" << subtitleId
                     << "error" << error;
            return;
        }
        qCInfo(faunPlaybackLog) << "Plex subtitle stream selection succeeded"
                 << "plexStreamID" << subtitleId;
        setPlaybackSubtitleStreamId(subtitleId);
        reportTimeline(QStringLiteral("playing"), timeMs, durationMs);
        if (m_playbackQuality.startsWith(QStringLiteral("transcode:"))) {
            reloadCurrentPlaybackStream();
        }
        });
    };

    if (m_playbackQuality.startsWith(QStringLiteral("transcode:"))) {
        setPlaybackStreamUrl("");
        QTimer::singleShot(350, this, applySelection);
    } else {
        applySelection();
    }
}

void AppContext::playQueuePrevious() {
    if (hasPreviousQueueItem())
        loadQueueItem(m_playQueueIndex - 1);
}

void AppContext::playQueueNext() {
    if (hasNextQueueItem())
        loadQueueItem(m_playQueueIndex + 1);
}

void AppContext::playQueueAt(int index) {
    if (index >= 0 && index < m_playQueue.size())
        loadQueueItem(index);
}

void AppContext::removePlayQueueItem(int index) {
    if (index < 0 || index >= m_playQueue.size())
        return;

    if (m_playQueue.size() == 1) {
        clearPlayQueue();
        return;
    }

    const int currentIndex = m_playQueueIndex;
    m_playQueue.removeAt(index);
    setPlayQueueJson(QString::fromUtf8(QJsonDocument(m_playQueue).toJson(QJsonDocument::Compact)));

    if (index == currentIndex) {
        loadQueueItem(qMin(index, m_playQueue.size() - 1));
    } else if (index < currentIndex) {
        setPlayQueueIndexValue(currentIndex - 1);
    } else {
        emit playQueueIndexChanged();
    }
}

void AppContext::movePlayQueueItem(int from, int to) {
    if (from < 0 || from >= m_playQueue.size() || to < 0 || to >= m_playQueue.size() || from == to)
        return;

    const int currentIndex = m_playQueueIndex;
    const QJsonValue item = m_playQueue.at(from);
    m_playQueue.removeAt(from);
    m_playQueue.insert(to, item);
    setPlayQueueJson(QString::fromUtf8(QJsonDocument(m_playQueue).toJson(QJsonDocument::Compact)));

    if (currentIndex == from) {
        setPlayQueueIndexValue(to);
    } else if (from < currentIndex && to >= currentIndex) {
        setPlayQueueIndexValue(currentIndex - 1);
    } else if (from > currentIndex && to <= currentIndex) {
        setPlayQueueIndexValue(currentIndex + 1);
    } else {
        emit playQueueIndexChanged();
    }
}

void AppContext::clearPlayQueue() {
    ++m_playbackRequestSerial;
    m_playQueue = {};
    setPlayQueueJson("[]");
    setPlayQueueIndexValue(-1);
    setPlaybackStreamUrl("");
    setPlaybackItemJson("{}");
    m_currentPlaybackItem = {};
    m_playbackQuality = QStringLiteral("original");
    emit playbackQualityChanged();
    setPlaybackQualityOptionsJson("[]");
    setPlaybackAudioStreamId({});
    setPlaybackSubtitleStreamId(QStringLiteral("0"));
    m_transcodeSessionId.clear();
    m_playbackSessionId.clear();
    m_pendingResumeStreamUrl.clear();
    setPlaybackResumePending(false);
    setResumeOffsetMs(0);
    if (m_playbackItemChaptersJson != "[]") {
        m_playbackItemChaptersJson = "[]";
        emit playbackItemChaptersJsonChanged();
    }
}

void AppContext::reportTimeline(const QString &state, qint64 timeMs, qint64 durationMs, bool continuing) {
    if (m_authToken.isEmpty() || m_serverUrl.isEmpty() || m_currentPlaybackItem.isEmpty()) return;

    QString base = m_serverUrl;
    while (base.endsWith('/')) base.chop(1);

    QUrl url(base + "/:/timeline");
    QUrlQuery query;
    query.addQueryItem("state", state);
    query.addQueryItem("time", QString::number(timeMs));
    query.addQueryItem("duration", QString::number(durationMs));
    query.addQueryItem("ratingKey", itemRatingKey(m_currentPlaybackItem));
    query.addQueryItem("key", m_currentPlaybackItem["key"].toString());
    if (continuing && state == QLatin1String("stopped"))
        query.addQueryItem("continuing", "1");
    if (!m_playbackAudioStreamId.isEmpty())
        query.addQueryItem("audioStreamID", m_playbackAudioStreamId);
    if (!m_playbackSubtitleStreamId.isEmpty())
        query.addQueryItem("subtitleStreamID", m_playbackSubtitleStreamId);
    if (!m_transcodeSessionId.isEmpty())
        query.addQueryItem("session", m_transcodeSessionId);
    query.addQueryItem("X-Plex-Token", m_authToken);
    url.setQuery(query);

    QUrl logUrl(url);
    QUrlQuery logQuery(logUrl);
    logQuery.removeAllQueryItems("X-Plex-Token");
    logUrl.setQuery(logQuery);
    qCDebug(faunPlaybackLog) << "Timeline request URL:" << logUrl.toString(QUrl::RemoveUserInfo);

    QNetworkRequest req(url);
    req.setHeader(QNetworkRequest::ContentTypeHeader, "application/x-www-form-urlencoded");
    req.setRawHeader("Accept", "application/json");
    req.setRawHeader("X-Plex-Client-Identifier", PlexClient::CLIENT_ID);
    req.setRawHeader("X-Plex-Product", PlexClient::PRODUCT);
    req.setRawHeader("X-Plex-Version", PlexClient::VERSION);
    req.setRawHeader("X-Plex-Platform", PlexClient::PLATFORM);
    req.setRawHeader("X-Plex-Device", PlexClient::DEVICE);
    req.setRawHeader("X-Plex-Token", m_authToken.toUtf8());
    if (!m_playbackSessionId.isEmpty())
        req.setRawHeader("X-Plex-Session-Identifier", m_playbackSessionId.toUtf8());

    auto *reply = m_nam->post(req, QByteArray());
    connect(reply, &QNetworkReply::finished, reply, &QNetworkReply::deleteLater);
}

void AppContext::scrobble() {
    if (m_authToken.isEmpty() || m_serverUrl.isEmpty() || m_currentPlaybackItem.isEmpty()) return;

    QString base = m_serverUrl;
    while (base.endsWith('/')) base.chop(1);

    QUrl url(base + "/:/scrobble");
    QUrlQuery query;
    query.addQueryItem("identifier", "com.plexapp.plugins.library");
    query.addQueryItem("key", itemRatingKey(m_currentPlaybackItem));
    url.setQuery(query);

    qCDebug(faunPlaybackLog) << "Scrobble request URL:" << sanitizedUrl(url);
    qCInfo(faunPlaybackLog) << "Scrobbling item:" << itemRatingKey(m_currentPlaybackItem);

    QNetworkRequest req(url);
    req.setRawHeader("Accept", "application/json");
    req.setRawHeader("X-Plex-Client-Identifier", PlexClient::CLIENT_ID);
    req.setRawHeader("X-Plex-Token", m_authToken.toUtf8());
    req.setRawHeader("X-Plex-Product", PlexClient::PRODUCT);
    req.setRawHeader("X-Plex-Platform", PlexClient::PLATFORM);

    auto *reply = m_nam->put(req, QByteArray());
    connect(reply, &QNetworkReply::finished, reply, &QNetworkReply::deleteLater);
}

void AppContext::unscrobble() {
    if (m_authToken.isEmpty() || m_serverUrl.isEmpty() || m_currentPlaybackItem.isEmpty()) return;

    QString base = m_serverUrl;
    while (base.endsWith('/')) base.chop(1);

    QUrl url(base + "/:/unscrobble");
    QUrlQuery query;
    query.addQueryItem("identifier", "com.plexapp.plugins.library");
    query.addQueryItem("key", itemRatingKey(m_currentPlaybackItem));
    url.setQuery(query);

    qCDebug(faunPlaybackLog) << "Unscrobble request URL:" << sanitizedUrl(url);
    qCInfo(faunPlaybackLog) << "Unscrobbling item:" << itemRatingKey(m_currentPlaybackItem);

    QNetworkRequest req(url);
    req.setRawHeader("Accept", "application/json");
    req.setRawHeader("X-Plex-Client-Identifier", PlexClient::CLIENT_ID);
    req.setRawHeader("X-Plex-Token", m_authToken.toUtf8());
    req.setRawHeader("X-Plex-Product", PlexClient::PRODUCT);
    req.setRawHeader("X-Plex-Platform", PlexClient::PLATFORM);

    auto *reply = m_nam->put(req, QByteArray());
    connect(reply, &QNetworkReply::finished, reply, &QNetworkReply::deleteLater);
}

void AppContext::markWatched(const QString &ratingKey) {
    setWatchedState(ratingKey, true);
}

void AppContext::markUnwatched(const QString &ratingKey) {
    setWatchedState(ratingKey, false);
}

void AppContext::setWatchedState(const QString &ratingKey, bool watched) {
    if (m_authToken.isEmpty() || m_serverUrl.isEmpty() || ratingKey.isEmpty())
        return;

    QString base = m_serverUrl;
    while (base.endsWith('/')) base.chop(1);

    QUrl url(base + (watched ? QStringLiteral("/:/scrobble") : QStringLiteral("/:/unscrobble")));
    QUrlQuery query;
    query.addQueryItem("identifier", "com.plexapp.plugins.library");
    query.addQueryItem("key", ratingKey);
    url.setQuery(query);

    qCInfo(faunPlaybackLog) << (watched ? "Marking item watched:" : "Marking item unwatched:") << ratingKey;

    QNetworkRequest req(url);
    req.setRawHeader("Accept", "application/json");
    req.setRawHeader("X-Plex-Client-Identifier", PlexClient::CLIENT_ID);
    req.setRawHeader("X-Plex-Token", m_authToken.toUtf8());
    req.setRawHeader("X-Plex-Product", PlexClient::PRODUCT);
    req.setRawHeader("X-Plex-Platform", PlexClient::PLATFORM);

    auto *reply = m_nam->put(req, QByteArray());
    connect(reply, &QNetworkReply::finished, this, [this, reply, ratingKey, watched]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            qCWarning(faunPlaybackLog) << "Failed to update watched state"
                     << "ratingKey" << ratingKey
                     << "watched" << watched
                     << "error" << reply->errorString();
            showToastMessage(watched ? QStringLiteral("Could not mark item watched") : QStringLiteral("Could not mark item unwatched"));
            return;
        }

        m_sectionCache.clear();
        m_childrenCache.clear();
        showItemDetail(ratingKey);
        refreshHubs();
    });
}

void AppContext::clearResumeOffset() {
    setResumeOffsetMs(0);
}

void AppContext::commitResumePlayback(bool fromBeginning) {
    if (!m_playbackResumePending)
        return;

    if (fromBeginning)
        setResumeOffsetMs(0);

    setPlaybackStreamUrl(m_pendingResumeStreamUrl);
    m_pendingResumeStreamUrl.clear();
    setPlaybackResumePending(false);
}

void AppContext::performSearch(const QString &query) {
    if (m_authToken.isEmpty() || m_serverUrl.isEmpty()) return;
    if (query.trimmed().isEmpty()) {
        setSearchResultsJson("[]");
        return;
    }

    m_client->fetchSearch(m_nam, m_serverUrl, m_authToken, query.trimmed(), [this](bool ok, const QString &error, const QVector<HubInfo> &hubs) {
        if (!ok) {
            qWarning("Search failed: %s", qPrintable(error));
            showToastMessage(error.isEmpty() ? QStringLiteral("Search failed") : QStringLiteral("Search failed: %1").arg(error));
            return;
        }
        QJsonArray arr;
        for (const auto &h : hubs)
            arr.append(h.toJson());
        setSearchResultsJson(QString::fromUtf8(QJsonDocument(arr).toJson(QJsonDocument::Compact)));
    });
}
