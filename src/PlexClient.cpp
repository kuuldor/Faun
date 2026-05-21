#include "PlexClient.h"
#include "Logging.h"

#include <QDebug>
#include <QUrlQuery>

namespace {
QString trimmedBaseUrl(QString baseUrl) {
    while (baseUrl.endsWith('/'))
        baseUrl.chop(1);
    return baseUrl;
}

QUrl resolvePmsUrl(const QString &baseUrl, QString key) {
    if (key.startsWith("http://") || key.startsWith("https://"))
        return QUrl(key);

    if (!key.startsWith('/'))
        key.prepend('/');

    return QUrl(trimmedBaseUrl(baseUrl) + key);
}

QString sanitizedUrl(QUrl url) {
    QUrlQuery query(url);
    if (query.hasQueryItem(QStringLiteral("X-Plex-Token")))
        query.removeAllQueryItems(QStringLiteral("X-Plex-Token"));
    url.setQuery(query);
    return url.toString(QUrl::RemoveUserInfo);
}
}

QNetworkRequest PlexClient::buildRequest(const QUrl &url, const QString &token) const {
    qCDebug(faunPlaybackLog) << "Plex request URL:" << sanitizedUrl(url);
    QNetworkRequest req(url);
    req.setHeader(QNetworkRequest::ContentTypeHeader, "application/json");
    req.setRawHeader("Accept", "application/json");
    req.setRawHeader("X-Plex-Client-Identifier", CLIENT_ID);
    req.setRawHeader("X-Plex-Product", PRODUCT);
    req.setRawHeader("X-Plex-Version", VERSION);
    req.setRawHeader("X-Plex-Platform", PLATFORM);
    req.setRawHeader("X-Plex-Device", DEVICE);
    if (!token.isEmpty())
        req.setRawHeader("X-Plex-Token", token.toUtf8());
    return req;
}

void PlexClient::requestPin(QNetworkAccessManager *nam, PinCallback callback) {
    QUrl url("https://plex.tv/api/v2/pins");
    auto req = buildRequest(url);
    auto *reply = nam->post(req, QByteArray());

    connect(reply, &QNetworkReply::finished, this, [reply, callback]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            callback(false, reply->errorString(), 0, {}, {});
            return;
        }
        QJsonDocument doc = QJsonDocument::fromJson(reply->readAll());
        QJsonObject obj = doc.object();
        qint64 id = static_cast<qint64>(obj["id"].toDouble());
        QString code = obj["code"].toString();
        QString token = obj["authToken"].toString();
        callback(true, {}, id, code, token);
    });
}

void PlexClient::checkPin(QNetworkAccessManager *nam, qint64 pinId, PinCallback callback) {
    QUrl url(QString("https://plex.tv/api/v2/pins/%1").arg(pinId));
    auto req = buildRequest(url);
    auto *reply = nam->get(req);

    connect(reply, &QNetworkReply::finished, this, [reply, callback]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            callback(false, reply->errorString(), 0, {}, {});
            return;
        }
        QJsonDocument doc = QJsonDocument::fromJson(reply->readAll());
        QJsonObject obj = doc.object();
        qint64 id = static_cast<qint64>(obj["id"].toDouble());
        QString code = obj["code"].toString();
        QString token = obj["authToken"].toString();
        callback(true, {}, id, code, token);
    });
}

void PlexClient::fetchResources(QNetworkAccessManager *nam, const QString &token, ServersCallback callback) {
    QUrl url("https://plex.tv/api/v2/resources?includeHttps=1&includeRelay=1");
    auto req = buildRequest(url, token);
    auto *reply = nam->get(req);

    connect(reply, &QNetworkReply::finished, this, [reply, callback]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            callback(false, reply->errorString(), {});
            return;
        }
        QJsonDocument doc = QJsonDocument::fromJson(reply->readAll());
        QJsonArray arr = doc.array();
        QVector<MediaServer> servers;
        for (const auto &val : arr) {
            QJsonObject res = val.toObject();
            QString provides = res["provides"].toString();
            if (!provides.contains("server"))
                continue;
            QString name = res["name"].toString("Unknown Server");
            QString machineId = res["clientIdentifier"].toString();
            QJsonArray connections = res["connections"].toArray();
            for (const auto &conn : connections) {
                QJsonObject c = conn.toObject();
                QString uri = c["uri"].toString();
                if (!uri.isEmpty()) {
                    servers.append({name, uri, machineId});
                }
            }
        }
        callback(true, {}, servers);
    });
}

void PlexClient::fetchHubs(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, HubsCallback callback) {
    QString urlStr = baseUrl;
    while (urlStr.endsWith('/')) urlStr.chop(1);
    urlStr += "/hubs";
    QUrl url(urlStr);
    QUrlQuery query(url);
    query.addQueryItem("count", "18");
    url.setQuery(query);
    auto req = buildRequest(url, token);
    req.setRawHeader("X-Plex-Container-Start", "0");
    req.setRawHeader("X-Plex-Container-Size", "18");
    auto *reply = nam->get(req);

    connect(reply, &QNetworkReply::finished, this, [reply, callback]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            callback(false, reply->errorString(), {});
            return;
        }
        QJsonDocument doc = QJsonDocument::fromJson(reply->readAll());
        QJsonObject container = doc.object()["MediaContainer"].toObject();
        QJsonArray hubArray = container["Hub"].toArray();
        QVector<HubInfo> hubs;
        for (const auto &val : hubArray) {
            hubs.append(parseHub(val.toObject()));
        }
        callback(true, {}, hubs);
    });
}

void PlexClient::fetchSearch(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &query, HubsCallback callback) {
    QString urlStr = trimmedBaseUrl(baseUrl) + "/hubs/search";
    QUrl url(urlStr);
    QUrlQuery urlQuery(url);
    urlQuery.addQueryItem("query", query);
    urlQuery.addQueryItem("limit", "6");
    url.setQuery(urlQuery);
    auto req = buildRequest(url, token);
    auto *reply = nam->get(req);

    connect(reply, &QNetworkReply::finished, this, [reply, callback]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            callback(false, reply->errorString(), {});
            return;
        }
        QJsonDocument doc = QJsonDocument::fromJson(reply->readAll());
        QJsonObject container = doc.object()["MediaContainer"].toObject();
        QJsonArray hubArray = container["Hub"].toArray();
        QVector<HubInfo> hubs;
        for (const auto &val : hubArray) {
            hubs.append(parseHub(val.toObject()));
        }
        callback(true, {}, hubs);
    });
}

void PlexClient::setPartStreamSelection(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &partId, const QString &audioStreamId, const QString &subtitleStreamId, Callback callback) {
    if (partId.isEmpty()) {
        callback(false, QStringLiteral("Missing media part id"));
        return;
    }

    QUrl url(trimmedBaseUrl(baseUrl) + "/library/parts/" + partId);
    QUrlQuery query(url);
    if (!audioStreamId.isEmpty())
        query.addQueryItem(QStringLiteral("audioStreamID"), audioStreamId);
    if (!subtitleStreamId.isEmpty())
        query.addQueryItem(QStringLiteral("subtitleStreamID"), subtitleStreamId);
    query.addQueryItem(QStringLiteral("allParts"), QStringLiteral("1"));
    url.setQuery(query);

    qCDebug(faunPlaybackLog) << "Plex PUT part stream selection"
             << "url" << sanitizedUrl(url)
             << "partId" << partId
             << "audioStreamID" << audioStreamId
             << "subtitleStreamID" << subtitleStreamId;

    auto req = buildRequest(url, token);
    auto *reply = nam->put(req, QByteArray());

    connect(reply, &QNetworkReply::finished, this, [reply, callback]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            qCWarning(faunPlaybackLog) << "Plex PUT part stream selection reply failed"
                     << "error" << reply->errorString();
            callback(false, reply->errorString());
            return;
        }
        qCInfo(faunPlaybackLog) << "Plex PUT part stream selection reply succeeded";
        callback(true, {});
    });
}

void PlexClient::fetchHub(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &hubKey, HubCallback callback) {
    QString urlStr = hubKey;
    if (!urlStr.startsWith("http://") && !urlStr.startsWith("https://")) {
        QString cleanBase = baseUrl;
        while (cleanBase.endsWith('/')) cleanBase.chop(1);
        if (!urlStr.startsWith('/')) urlStr.prepend('/');
        urlStr.prepend(cleanBase);
    }

    QUrl url(urlStr);
    QUrlQuery query(url);
    query.removeQueryItem("count");
    query.addQueryItem("count", "200");
    url.setQuery(query);
    auto req = buildRequest(url, token);
    req.setRawHeader("X-Plex-Container-Start", "0");
    req.setRawHeader("X-Plex-Container-Size", "200");
    auto *reply = nam->get(req);

    connect(reply, &QNetworkReply::finished, this, [reply, callback]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            callback(false, reply->errorString(), {});
            return;
        }

        QJsonDocument doc = QJsonDocument::fromJson(reply->readAll());
        QJsonObject container = doc.object()["MediaContainer"].toObject();
        QJsonArray hubs = container["Hub"].toArray();
        if (!hubs.isEmpty()) {
            callback(true, {}, parseHub(hubs.first().toObject()));
            return;
        }

        HubInfo hub;
        hub.title = container["title"].toString("Untitled");
        hub.key = container["key"].toString();
        hub.hubType = container["type"].toString();
        hub.size = container["totalSize"].toInt(container["size"].toInt());

        QJsonArray metadata = container["Directory"].toArray();
        const QJsonArray metadataItems = container["Metadata"].toArray();
        for (const auto &item : metadataItems)
            metadata.append(item);

        for (const auto &val : metadata)
            hub.items.append(parseMediaItem(val.toObject()));

        QJsonArray itemList;
        for (const auto &item : hub.items)
            itemList.append(item.toJson());
        hub.itemList = itemList;
        if (hub.size == 0)
            hub.size = hub.items.size();

        callback(true, {}, hub);
    });
}

HubInfo PlexClient::parseHub(const QJsonObject &obj) {
    HubInfo hub;
    hub.title = obj["title"].toString("Untitled");
    hub.key = obj["key"].toString();
    hub.hubType = obj["type"].toString();
    hub.size = obj["totalSize"].toInt(obj["size"].toInt());
    QJsonArray metadata = obj["Directory"].toArray();
    const QJsonArray metadataItems = obj["Metadata"].toArray();
    for (const auto &item : metadataItems)
        metadata.append(item);
    hub.items.clear();
    for (const auto &val : metadata) {
        hub.items.append(parseMediaItem(val.toObject()));
    }
    if (hub.size == 0) hub.size = hub.items.size();

    QJsonArray itemList;
    for (const auto &item : hub.items) {
        itemList.append(item.toJson());
    }
    hub.itemList = itemList;
    return hub;
}

MediaItem PlexClient::parseMediaItem(const QJsonObject &obj) {
    return MediaItem::fromJson(obj);
}

QJsonObject PlexClient::normalizeMediaObject(const QJsonObject &obj) {
    QJsonObject normalized = obj;
    const auto item = MediaItem::fromJson(obj);
    const auto common = item.toJson();

    for (auto it = common.constBegin(); it != common.constEnd(); ++it)
        normalized.insert(it.key(), it.value());

    const QString subtype = item.mediaType.isEmpty() ? obj["type"].toString() : item.mediaType;
    QString kind = "unknown";
    if (subtype == "movie" || subtype == "episode" || subtype == "track" || subtype == "clip") {
        kind = "playable";
    } else if (subtype == "show" || subtype == "season" || subtype == "album" || subtype == "photoalbum" || subtype == "collection") {
        kind = "collection";
    } else if (subtype == "artist" || subtype == "person" || subtype == "role" || subtype == "director") {
        kind = "person";
    } else if (subtype == "photo") {
        kind = "photo";
    } else if (subtype == "playlist") {
        kind = "playlist";
    }

    normalized["item_kind"] = kind;
    normalized["item_subtype"] = subtype.isEmpty() ? QString("unknown") : subtype;

    return normalized;
}

QJsonArray PlexClient::normalizeMediaArray(const QJsonArray &arr) {
    QJsonArray normalized;
    for (const auto &val : arr)
        normalized.append(normalizeMediaObject(val.toObject()));
    return normalized;
}

QJsonObject HubInfo::toJson() const {
    QJsonObject obj;
    obj["title"] = title;
    obj["key"] = key;
    obj["hub_type"] = hubType;
    obj["size"] = size;
    QJsonArray arr;
    for (const auto &item : items) {
        arr.append(item.toJson());
    }
    obj["items"] = arr;
    return obj;
}

HubInfo HubInfo::fromJson(const QJsonObject &obj) {
    HubInfo hub;
    hub.title = obj["title"].toString();
    hub.key = obj["key"].toString();
    hub.hubType = obj["hub_type"].toString();
    hub.size = obj["size"].toInt();
    hub.itemList = obj["items"].toArray();
    return hub;
}

void PlexClient::fetchLibrarySections(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, SectionsCallback callback) {
    QString urlStr = baseUrl;
    while (urlStr.endsWith('/')) urlStr.chop(1);
    urlStr += "/library/sections";
    QUrl url(urlStr);
    auto req = buildRequest(url, token);
    auto *reply = nam->get(req);

    connect(reply, &QNetworkReply::finished, this, [reply, callback]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            callback(false, reply->errorString(), {});
            return;
        }
        QJsonDocument doc = QJsonDocument::fromJson(reply->readAll());
        QJsonArray directories = doc.object()["MediaContainer"].toObject()["Directory"].toArray();
        callback(true, {}, directories);
    });
}

void PlexClient::fetchSectionDetails(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &sectionKey, ObjectCallback callback) {
    QString urlStr = trimmedBaseUrl(baseUrl) + "/library/sections/" + sectionKey;
    QUrl url(urlStr);
    QUrlQuery query(url);
    query.addQueryItem("includeDetails", "1");
    url.setQuery(query);
    auto req = buildRequest(url, token);
    auto *reply = nam->get(req);

    connect(reply, &QNetworkReply::finished, this, [reply, callback]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            callback(false, reply->errorString(), {});
            return;
        }

        QJsonDocument doc = QJsonDocument::fromJson(reply->readAll());
        callback(true, {}, doc.object()["MediaContainer"].toObject());
    });
}

void PlexClient::fetchSectionHubs(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &sectionKey, HubsCallback callback) {
    QString urlStr = trimmedBaseUrl(baseUrl) + "/hubs/sections/" + sectionKey;
    QUrl url(urlStr);
    QUrlQuery query(url);
    query.addQueryItem("count", "18");
    url.setQuery(query);
    auto req = buildRequest(url, token);
    auto *reply = nam->get(req);

    connect(reply, &QNetworkReply::finished, this, [reply, callback]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            callback(false, reply->errorString(), {});
            return;
        }

        QJsonDocument doc = QJsonDocument::fromJson(reply->readAll());
        QJsonArray hubArray = doc.object()["MediaContainer"].toObject()["Hub"].toArray();
        QVector<HubInfo> hubs;
        for (const auto &val : hubArray)
            hubs.append(parseHub(val.toObject()));
        callback(true, {}, hubs);
    });
}

void PlexClient::fetchSectionCategories(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &sectionKey, SectionsCallback callback) {
    QUrl url(trimmedBaseUrl(baseUrl) + "/library/sections/" + sectionKey + "/categories");
    auto req = buildRequest(url, token);
    auto *reply = nam->get(req);

    connect(reply, &QNetworkReply::finished, this, [reply, callback]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            callback(false, reply->errorString(), {});
            return;
        }

        QJsonDocument doc = QJsonDocument::fromJson(reply->readAll());
        callback(true, {}, doc.object()["MediaContainer"].toObject()["Directory"].toArray());
    });
}

void PlexClient::fetchSectionFilterOptions(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &filterKey, SectionsCallback callback) {
    QUrl url = resolvePmsUrl(baseUrl, filterKey);
    auto req = buildRequest(url, token);
    auto *reply = nam->get(req);

    connect(reply, &QNetworkReply::finished, this, [reply, callback]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            callback(false, reply->errorString(), {});
            return;
        }

        QJsonDocument doc = QJsonDocument::fromJson(reply->readAll());
        callback(true, {}, doc.object()["MediaContainer"].toObject()["Directory"].toArray());
    });
}

void PlexClient::fetchSectionContents(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &sectionKey, SectionsCallback callback) {
    fetchSectionContentsByKey(nam, baseUrl, token, "/library/sections/" + sectionKey + "/all", callback);
}

void PlexClient::fetchSectionContentsByKey(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &contentKey, SectionsCallback callback) {
    QUrl url = resolvePmsUrl(baseUrl, contentKey);
    auto req = buildRequest(url, token);
    auto *reply = nam->get(req);

    connect(reply, &QNetworkReply::finished, this, [reply, callback]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            callback(false, reply->errorString(), {});
            return;
        }
        QJsonDocument doc = QJsonDocument::fromJson(reply->readAll());
        QJsonObject container = doc.object()["MediaContainer"].toObject();
        QJsonArray metadata = container["Directory"].toArray();
        const QJsonArray metadataItems = container["Metadata"].toArray();
        for (const auto &item : metadataItems)
            metadata.append(item);
        callback(true, {}, PlexClient::normalizeMediaArray(metadata));
    });
}

void PlexClient::fetchItemDetails(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &ratingKey, SectionsCallback callback) {
    QString urlStr = baseUrl;
    while (urlStr.endsWith('/')) urlStr.chop(1);
    urlStr += "/library/metadata/" + ratingKey;
    QUrl url(urlStr);
    QUrlQuery query;
    query.addQueryItem("includeChapters", "1");
    url.setQuery(query);
    auto req = buildRequest(url, token);
    auto *reply = nam->get(req);

    connect(reply, &QNetworkReply::finished, this, [reply, callback]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            callback(false, reply->errorString(), {});
            return;
        }
        QJsonDocument doc = QJsonDocument::fromJson(reply->readAll());
        QJsonArray metadata = doc.object()["MediaContainer"].toObject()["Metadata"].toArray();
        metadata = PlexClient::normalizeMediaArray(metadata);
        callback(true, {}, metadata);
    });
}

void PlexClient::fetchItemExtras(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &ratingKey, SectionsCallback callback) {
    QUrl url(trimmedBaseUrl(baseUrl) + "/library/metadata/" + ratingKey + "/extras");
    auto req = buildRequest(url, token);
    auto *reply = nam->get(req);

    connect(reply, &QNetworkReply::finished, this, [reply, callback]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            callback(false, reply->errorString(), {});
            return;
        }
        QJsonDocument doc = QJsonDocument::fromJson(reply->readAll());
        QJsonObject container = doc.object()["MediaContainer"].toObject();
        QJsonArray metadata = container["Directory"].toArray();
        const QJsonArray metadataItems = container["Metadata"].toArray();
        for (const auto &item : metadataItems)
            metadata.append(item);
        callback(true, {}, PlexClient::normalizeMediaArray(metadata));
    });
}

void PlexClient::fetchRelatedHubs(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &ratingKey, HubsCallback callback) {
    QUrl url(trimmedBaseUrl(baseUrl) + "/hubs/metadata/" + ratingKey + "/related");
    QUrlQuery query(url);
    query.addQueryItem("count", "18");
    url.setQuery(query);
    auto req = buildRequest(url, token);
    req.setRawHeader("X-Plex-Container-Start", "0");
    req.setRawHeader("X-Plex-Container-Size", "18");
    auto *reply = nam->get(req);

    connect(reply, &QNetworkReply::finished, this, [reply, callback]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            callback(false, reply->errorString(), {});
            return;
        }
        QJsonDocument doc = QJsonDocument::fromJson(reply->readAll());
        QJsonArray hubArray = doc.object()["MediaContainer"].toObject()["Hub"].toArray();
        QVector<HubInfo> hubs;
        for (const auto &val : hubArray)
            hubs.append(parseHub(val.toObject()));
        callback(true, {}, hubs);
    });
}

void PlexClient::fetchSimilarItems(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &ratingKey, SectionsCallback callback) {
    QUrl url(trimmedBaseUrl(baseUrl) + "/library/metadata/" + ratingKey + "/similar");
    QUrlQuery query(url);
    query.addQueryItem("limit", "18");
    url.setQuery(query);
    auto req = buildRequest(url, token);
    req.setRawHeader("X-Plex-Container-Start", "0");
    req.setRawHeader("X-Plex-Container-Size", "18");
    auto *reply = nam->get(req);

    connect(reply, &QNetworkReply::finished, this, [reply, callback]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            callback(false, reply->errorString(), {});
            return;
        }
        QJsonDocument doc = QJsonDocument::fromJson(reply->readAll());
        QJsonObject container = doc.object()["MediaContainer"].toObject();
        QJsonArray metadata = container["Directory"].toArray();
        const QJsonArray metadataItems = container["Metadata"].toArray();
        for (const auto &item : metadataItems)
            metadata.append(item);
        callback(true, {}, PlexClient::normalizeMediaArray(metadata));
    });
}

void PlexClient::fetchMetadataTree(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &ratingKey, ObjectCallback callback) {
    QString urlStr = baseUrl;
    while (urlStr.endsWith('/')) urlStr.chop(1);
    urlStr += "/library/metadata/" + ratingKey + "/tree";
    QUrl url(urlStr);
    auto req = buildRequest(url, token);
    auto *reply = nam->get(req);

    connect(reply, &QNetworkReply::finished, this, [reply, callback]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            callback(false, reply->errorString(), {});
            return;
        }
        QJsonDocument doc = QJsonDocument::fromJson(reply->readAll());
        callback(true, {}, doc.object()["MediaContainer"].toObject());
    });
}

void PlexClient::fetchChildren(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &ratingKey, SectionsCallback callback) {
    QString urlStr = baseUrl;
    while (urlStr.endsWith('/')) urlStr.chop(1);
    urlStr += "/library/metadata/" + ratingKey + "/children";
    QUrl url(urlStr);
    auto req = buildRequest(url, token);
    auto *reply = nam->get(req);

    connect(reply, &QNetworkReply::finished, this, [reply, callback]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            callback(false, reply->errorString(), {});
            return;
        }
        QJsonDocument doc = QJsonDocument::fromJson(reply->readAll());
        QJsonObject container = doc.object()["MediaContainer"].toObject();
        QJsonArray metadata = container["Directory"].toArray();
        const QJsonArray metadataItems = container["Metadata"].toArray();
        for (const auto &item : metadataItems)
            metadata.append(item);
        callback(true, {}, PlexClient::normalizeMediaArray(metadata));
    });
}

void PlexClient::fetchAllLeaves(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &ratingKey, SectionsCallback callback) {
    QString urlStr = baseUrl;
    while (urlStr.endsWith('/')) urlStr.chop(1);
    urlStr += "/library/metadata/" + ratingKey + "/allLeaves";
    QUrl url(urlStr);
    auto req = buildRequest(url, token);
    auto *reply = nam->get(req);

    connect(reply, &QNetworkReply::finished, this, [reply, callback]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            callback(false, reply->errorString(), {});
            return;
        }
        QJsonDocument doc = QJsonDocument::fromJson(reply->readAll());
        QJsonObject container = doc.object()["MediaContainer"].toObject();
        QJsonArray metadata = container["Directory"].toArray();
        const QJsonArray metadataItems = container["Metadata"].toArray();
        for (const auto &item : metadataItems)
            metadata.append(item);
        callback(true, {}, PlexClient::normalizeMediaArray(metadata));
    });
}

void PlexClient::fetchPlaylistItems(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &playlistKey, SectionsCallback callback) {
    QString urlStr = baseUrl;
    while (urlStr.endsWith('/')) urlStr.chop(1);
    urlStr += "/playlists/" + playlistKey + "/items";
    QUrl url(urlStr);
    auto req = buildRequest(url, token);
    auto *reply = nam->get(req);

    connect(reply, &QNetworkReply::finished, this, [reply, callback]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            callback(false, reply->errorString(), {});
            return;
        }
        QJsonDocument doc = QJsonDocument::fromJson(reply->readAll());
        QJsonObject container = doc.object()["MediaContainer"].toObject();
        QJsonArray metadata = container["Directory"].toArray();
        const QJsonArray metadataItems = container["Metadata"].toArray();
        for (const auto &item : metadataItems)
            metadata.append(item);
        callback(true, {}, PlexClient::normalizeMediaArray(metadata));
    });
}

void PlexClient::fetchPersonDetails(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &personId, SectionsCallback callback) {
    QString urlStr = baseUrl;
    while (urlStr.endsWith('/')) urlStr.chop(1);
    urlStr += "/library/people/" + personId;
    QUrl url(urlStr);
    auto req = buildRequest(url, token);
    auto *reply = nam->get(req);

    connect(reply, &QNetworkReply::finished, this, [reply, callback]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            callback(false, reply->errorString(), {});
            return;
        }
        QJsonDocument doc = QJsonDocument::fromJson(reply->readAll());
        QJsonArray people = doc.object()["MediaContainer"].toObject()["Directory"].toArray();
        callback(true, {}, people);
    });
}

void PlexClient::fetchPersonMedia(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &personId, SectionsCallback callback) {
    QString urlStr = baseUrl;
    while (urlStr.endsWith('/')) urlStr.chop(1);
    urlStr += "/library/people/" + personId + "/media";
    QUrl url(urlStr);
    auto req = buildRequest(url, token);
    auto *reply = nam->get(req);

    connect(reply, &QNetworkReply::finished, this, [reply, callback]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            callback(false, reply->errorString(), {});
            return;
        }
        QJsonDocument doc = QJsonDocument::fromJson(reply->readAll());
        QJsonObject container = doc.object()["MediaContainer"].toObject();
        QJsonArray media = container["Directory"].toArray();
        const QJsonArray metadata = container["Metadata"].toArray();
        for (const auto &item : metadata)
            media.append(item);
        callback(true, {}, PlexClient::normalizeMediaArray(media));
    });
}
