#include "PlexClient.h"
#include "Logging.h"

#include <QDebug>
#include <QDateTime>
#include <QTimer>
#include <QUrlQuery>
#include <QUuid>

#include <cstdio>
#include <memory>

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

void appendObject(QJsonArray *array, const QJsonObject &object, const QString &path, QStringList *paths) {
    if (object.isEmpty())
        return;
    array->append(object);
    paths->append(path);
}

void appendArray(QJsonArray *array, const QJsonArray &source, const QString &path, QStringList *paths) {
    if (source.isEmpty())
        return;
    for (const auto &value : source)
        array->append(value.toObject());
    paths->append(path + QStringLiteral("[%1]").arg(source.size()));
}

QJsonArray extractLiveTvTuneMetadata(const QJsonObject &container, QStringList *paths) {
    QJsonArray metadata;
    appendArray(&metadata, container["Metadata"].toArray(), QStringLiteral("MediaContainer.Metadata"), paths);

    const QJsonArray subscriptions = container["MediaSubscription"].toArray();
    for (int i = 0; i < subscriptions.size(); ++i) {
        const QJsonObject subscription = subscriptions.at(i).toObject();
        appendObject(&metadata, subscription["Metadata"].toObject(), QStringLiteral("MediaContainer.MediaSubscription[%1].Metadata").arg(i), paths);
        appendObject(&metadata, subscription["Video"].toObject(), QStringLiteral("MediaContainer.MediaSubscription[%1].Video").arg(i), paths);

        const QJsonArray operations = subscription["MediaGrabOperation"].toArray();
        for (int j = 0; j < operations.size(); ++j) {
            const QJsonObject operation = operations.at(j).toObject();
            appendObject(&metadata, operation["Metadata"].toObject(), QStringLiteral("MediaContainer.MediaSubscription[%1].MediaGrabOperation[%2].Metadata").arg(i).arg(j), paths);
        }
    }

    const QJsonArray operations = container["MediaGrabOperation"].toArray();
    for (int i = 0; i < operations.size(); ++i) {
        const QJsonObject operation = operations.at(i).toObject();
        appendObject(&metadata, operation["Metadata"].toObject(), QStringLiteral("MediaContainer.MediaGrabOperation[%1].Metadata").arg(i), paths);
    }

    return metadata;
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

void PlexClient::fetchMediaProviders(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, SectionsCallback callback) {
    QUrl url(trimmedBaseUrl(baseUrl) + "/media/providers");
    auto req = buildRequest(url, token);
    auto *reply = nam->get(req);

    connect(reply, &QNetworkReply::finished, this, [reply, callback]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            callback(false, reply->errorString(), {});
            return;
        }

        QJsonDocument doc = QJsonDocument::fromJson(reply->readAll());
        QJsonArray providers = doc.object()["MediaContainer"].toObject()["MediaProvider"].toArray();
        callback(true, {}, providers);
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

void PlexClient::fetchHubsByKey(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &hubKey, HubsCallback callback) {
    QUrl url = resolvePmsUrl(baseUrl, hubKey);
    QUrlQuery query(url);
    query.removeQueryItem("count");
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
        for (const auto &val : hubArray)
            hubs.append(parseHub(val.toObject()));

        if (hubs.isEmpty()) {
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
            if (!hub.itemList.isEmpty())
                hubs.append(hub);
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

        QJsonArray itemList;
        for (const auto &val : metadata) {
            const QJsonObject item = val.toObject();
            hub.items.append(parseMediaItem(item));
            itemList.append(normalizeMediaObject(item));
        }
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

    QJsonArray itemList;
    for (const auto &val : metadata) {
        const QJsonObject item = val.toObject();
        hub.items.append(parseMediaItem(item));
        itemList.append(normalizeMediaObject(item));
    }
    hub.itemList = itemList;
    if (hub.size == 0) hub.size = hub.items.size();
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
    if (!itemList.isEmpty()) {
        obj["items"] = itemList;
        return obj;
    }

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

void PlexClient::fetchLiveTvChannels(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &providerIdentifier, SectionsCallback callback) {
    if (providerIdentifier.isEmpty()) {
        callback(false, QStringLiteral("Missing Live TV provider identifier"), {});
        return;
    }

    const QString key = QStringLiteral("/") + providerIdentifier + QStringLiteral("/lineups/dvr/channels");
    QUrl url = resolvePmsUrl(baseUrl, key);
    QUrlQuery query(url);
    query.addQueryItem(QStringLiteral("X-Plex-Provider-Version"), QStringLiteral("7.2"));
    query.addQueryItem(QStringLiteral("X-Plex-Text-Format"), QStringLiteral("plain"));
    query.addQueryItem(QStringLiteral("X-Plex-Language"), QStringLiteral("en"));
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
        QJsonObject container = doc.object()["MediaContainer"].toObject();
        QJsonArray channels = container["Channel"].toArray();
        if (channels.isEmpty())
            channels = container["Directory"].toArray();
        if (channels.isEmpty())
            channels = container["Metadata"].toArray();
        callback(true, {}, PlexClient::normalizeMediaArray(channels));
    });
}

void PlexClient::fetchLiveTvGuide(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &providerIdentifier, qint64 beginsAt, qint64 endsAt, SectionsCallback callback) {
    if (providerIdentifier.isEmpty()) {
        callback(true, {}, {});
        return;
    }

    auto extractItems = [](const QJsonObject &container) -> QJsonArray {
        QJsonArray items = container[QStringLiteral("Metadata")].toArray();
        const QStringList keys = { QStringLiteral("Directory"), QStringLiteral("Video"), QStringLiteral("Channel"), QStringLiteral("Grid"), QStringLiteral("Guide"), QStringLiteral("MediaSubscription") };
        for (const auto &k : keys) {
            const QJsonArray vals = container[k].toArray();
            for (const auto &v : vals)
                items.append(v);
        }
        return items;
    };

    auto fetchWatchNowFallback = [=]() {
        QUrl wnUrl = resolvePmsUrl(baseUrl, QStringLiteral("/") + providerIdentifier + QStringLiteral("/watchnow/all"));
        qWarning().noquote() << "LIVE_TV_GUIDE" << "watchnow-all" << sanitizedUrl(wnUrl);
        auto req = buildRequest(wnUrl, token);
        req.setRawHeader("X-Plex-Container-Start", "0");
        req.setRawHeader("X-Plex-Container-Size", "2000");
        auto *reply = nam->get(req);
        connect(reply, &QNetworkReply::finished, this, [reply, callback, extractItems]() {
            reply->deleteLater();
            QJsonArray items;
            if (reply->error() == QNetworkReply::NoError) {
                QJsonObject c = QJsonDocument::fromJson(reply->readAll()).object()[QStringLiteral("MediaContainer")].toObject();
                items = extractItems(c);
            } else {
                qWarning().noquote() << "LIVE_TV_GUIDE_ERR watchnow-all" << reply->errorString();
            }
            const QJsonArray normalized = normalizeMediaArray(items);
            qWarning().noquote() << "LIVE_TV_GUIDE_RESP watchnow-all items" << normalized.size();
            if (!normalized.isEmpty())
                qWarning().noquote() << "LIVE_TV_GUIDE_FIRST watchnow-all" << QString::fromUtf8(QJsonDocument(normalized.first().toObject()).toJson(QJsonDocument::Compact)).left(2000);
            callback(true, {}, normalized);
        });
    };

    QUrl gridUrl = resolvePmsUrl(baseUrl, QStringLiteral("/") + providerIdentifier + QStringLiteral("/grid"));
    {
        QUrlQuery q;
        q.addQueryItem(QStringLiteral("sort"), QStringLiteral("beginsAt"));
        q.addQueryItem(QStringLiteral("endsAt>>"), QString::number(beginsAt));
        q.addQueryItem(QStringLiteral("beginsAt<<"), QString::number(endsAt));
        q.addQueryItem(QStringLiteral("X-Plex-Provider-Version"), QStringLiteral("7.2"));
        q.addQueryItem(QStringLiteral("X-Plex-Text-Format"), QStringLiteral("plain"));
        q.addQueryItem(QStringLiteral("X-Plex-Language"), QStringLiteral("en"));
        gridUrl.setQuery(q);
    }
    qWarning().noquote() << "LIVE_TV_GUIDE" << "grid" << sanitizedUrl(gridUrl);
    {
        auto req = buildRequest(gridUrl, token);
        req.setRawHeader("X-Plex-Container-Start", "0");
        req.setRawHeader("X-Plex-Container-Size", "2000");
        auto *reply = nam->get(req);
        connect(reply, &QNetworkReply::finished, this, [reply, callback, extractItems, fetchWatchNowFallback]() {
            reply->deleteLater();
            QJsonArray items;
            if (reply->error() == QNetworkReply::NoError) {
                QJsonObject c = QJsonDocument::fromJson(reply->readAll()).object()[QStringLiteral("MediaContainer")].toObject();
                items = extractItems(c);
            } else {
                qWarning().noquote() << "LIVE_TV_GUIDE_ERR grid" << reply->errorString();
            }
            const QJsonArray normalized = normalizeMediaArray(items);
            qWarning().noquote() << "LIVE_TV_GUIDE_RESP grid items" << normalized.size();
            if (!normalized.isEmpty())
                qWarning().noquote() << "LIVE_TV_GUIDE_FIRST grid" << QString::fromUtf8(QJsonDocument(normalized.first().toObject()).toJson(QJsonDocument::Compact)).left(2000);
            if (!normalized.isEmpty()) {
                callback(true, {}, normalized);
                return;
            }
            fetchWatchNowFallback();
        });
    }
}

void PlexClient::tuneLiveTvChannel(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &dvrId, const QString &channelIdentifier, SectionsCallback callback) {
    if (dvrId.isEmpty() || channelIdentifier.isEmpty()) {
        callback(false, QStringLiteral("Missing Live TV DVR or channel identifier"), {});
        return;
    }

    QUrl url(trimmedBaseUrl(baseUrl) + QStringLiteral("/livetv/dvrs/") + dvrId + QStringLiteral("/channels/") + QUrl::toPercentEncoding(channelIdentifier) + QStringLiteral("/tune"));
    QUrlQuery query(url);
    query.addQueryItem(QStringLiteral("X-Plex-Product"), QString::fromLatin1(PRODUCT));
    query.addQueryItem(QStringLiteral("X-Plex-Version"), QString::fromLatin1(VERSION));
    query.addQueryItem(QStringLiteral("X-Plex-Client-Identifier"), QString::fromLatin1(CLIENT_ID));
    query.addQueryItem(QStringLiteral("X-Plex-Platform"), QString::fromLatin1(PLATFORM));
    query.addQueryItem(QStringLiteral("X-Plex-Device"), QString::fromLatin1(DEVICE));
    query.addQueryItem(QStringLiteral("X-Plex-Model"), QStringLiteral("standalone"));
    query.addQueryItem(QStringLiteral("X-Plex-Features"), QStringLiteral("external-media,indirect-media,hub-style-list"));
    query.addQueryItem(QStringLiteral("X-Plex-Language"), QStringLiteral("en"));
    if (!token.isEmpty())
        query.addQueryItem(QStringLiteral("X-Plex-Token"), token);
    query.addQueryItem(QStringLiteral("X-Plex-Session-Id"), QUuid::createUuid().toString(QUuid::WithoutBraces));
    query.addQueryItem(QStringLiteral("X-Plex-Playback-Session-Id"), QUuid::createUuid().toString(QUuid::WithoutBraces));
    query.addQueryItem(QStringLiteral("X-Plex-Playback-Id"), QUuid::createUuid().toString(QUuid::WithoutBraces));
    query.addQueryItem(QStringLiteral("X-Plex-Session-Identifier"), QUuid::createUuid().toString(QUuid::WithoutBraces));
    url.setQuery(query);
    constexpr int maxAttempts = 4;
    constexpr int retryDelayMs = 900;
    auto sendAttempt = std::make_shared<std::function<void(int)>>();
    *sendAttempt = [=](int attempt) {
        auto req = buildRequest(url, token);
        auto *reply = nam->post(req, QByteArray());

        connect(reply, &QNetworkReply::finished, this, [=]() {
            reply->deleteLater();
            const QByteArray body = reply->readAll();
            const int status = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
            const QString contentType = reply->header(QNetworkRequest::ContentTypeHeader).toString();
            qWarning().noquote() << "LIVE_TV_TUNE_RESPONSE_STATUS" << status
                                 << "attempt" << attempt + 1
                                 << "networkError" << static_cast<int>(reply->error())
                                 << "error" << reply->errorString()
                                 << "contentType" << contentType;
            if (reply->error() != QNetworkReply::NoError) {
                QString error = reply->errorString();
                if (status > 0)
                    error += QStringLiteral(" (HTTP %1)").arg(status);
                if (!body.isEmpty())
                    error += QStringLiteral(": %1").arg(QString::fromUtf8(body).left(500));
                callback(false, error, {});
                return;
            }

            QJsonDocument doc = QJsonDocument::fromJson(body);
            const QJsonObject container = doc.object()["MediaContainer"].toObject();
            QStringList metadataPaths;
            QJsonArray metadata = extractLiveTvTuneMetadata(container, &metadataPaths);
            if (metadata.isEmpty()) {
                const int containerStatus = container[QStringLiteral("status")].toInt(0);
                if (containerStatus < 0 && attempt + 1 < maxAttempts) {
                    qWarning().noquote() << "LIVE_TV_TUNE_RETRY status" << containerStatus
                                         << "message" << container[QStringLiteral("message")].toString()
                                         << "nextAttempt" << attempt + 2;
                    QTimer::singleShot(retryDelayMs, this, [sendAttempt, attempt]() {
                        (*sendAttempt)(attempt + 1);
                    });
                    return;
                }
                const QString error = QStringLiteral("Live TV tune response did not contain Metadata. Container keys: %1")
                    .arg(container.keys().join(QStringLiteral(", ")));
                callback(false, error, {});
                return;
            }
            QJsonArray normalized = PlexClient::normalizeMediaArray(metadata);
            callback(true, {}, normalized);
        });
    };
    (*sendAttempt)(0);
}

void PlexClient::fetchSubscriptions(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, bool includeGrabs, bool includeStorage, SectionsCallback callback) {
    QUrl url = resolvePmsUrl(baseUrl, QStringLiteral("/media/subscriptions"));
    QUrlQuery query(url);
    if (includeGrabs)
        query.addQueryItem(QStringLiteral("includeGrabs"), QStringLiteral("1"));
    if (includeStorage)
        query.addQueryItem(QStringLiteral("includeStorage"), QStringLiteral("1"));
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
        QJsonObject container = doc.object()[QStringLiteral("MediaContainer")].toObject();
        QJsonArray subs = container[QStringLiteral("MediaSubscription")].toArray();
        callback(true, {}, subs);
    });
}

void PlexClient::fetchScheduledRecordings(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, SectionsCallback callback) {
    QUrl url = resolvePmsUrl(baseUrl, QStringLiteral("/media/subscriptions/scheduled"));
    auto req = buildRequest(url, token);
    auto *reply = nam->get(req);

    connect(reply, &QNetworkReply::finished, this, [reply, callback]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            callback(false, reply->errorString(), {});
            return;
        }
        QJsonDocument doc = QJsonDocument::fromJson(reply->readAll());
        QJsonObject container = doc.object()[QStringLiteral("MediaContainer")].toObject();
        QJsonArray ops = container[QStringLiteral("MediaGrabOperation")].toArray();
        auto appendMetadataAsGrab = [](QJsonArray *target, const QJsonArray &items, const QString &source) {
            for (const auto &itemVal : items) {
                const QJsonObject metadata = itemVal.toObject();
                if (metadata.isEmpty())
                    continue;
                const qint64 beginsAt = metadata[QStringLiteral("beginsAt")].toVariant().toLongLong();
                QJsonObject grab;
                QString id = metadata[QStringLiteral("ratingKey")].toString();
                if (id.isEmpty())
                    id = metadata[QStringLiteral("key")].toString();
                if (id.isEmpty())
                    id = QStringLiteral("%1|%2|%3").arg(source, metadata[QStringLiteral("title")].toString()).arg(beginsAt);
                grab[QStringLiteral("id")] = id;
                grab[QStringLiteral("status")] = beginsAt > 0 && beginsAt < QDateTime::currentSecsSinceEpoch() ? QStringLiteral("complete") : QStringLiteral("scheduled");
                grab[QStringLiteral("Metadata")] = metadata;
                target->append(grab);
            }
        };

        if (ops.isEmpty()) {
            const QJsonArray video = container[QStringLiteral("Video")].toArray();
            appendMetadataAsGrab(&ops, video, QStringLiteral("scheduled.Video"));
        }
        if (ops.isEmpty()) {
            const QJsonArray metadata = container[QStringLiteral("Metadata")].toArray();
            appendMetadataAsGrab(&ops, metadata, QStringLiteral("scheduled.Metadata"));
        }
        callback(true, {}, ops);
    });
}

void PlexClient::fetchSubscriptionTemplate(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &guid, SectionsCallback callback) {
    if (guid.isEmpty()) {
        callback(false, QStringLiteral("Missing GUID"), {});
        return;
    }
    QUrl url = resolvePmsUrl(baseUrl, QStringLiteral("/media/subscriptions/template"));
    QUrlQuery query(url);
    query.addQueryItem(QStringLiteral("guid"), guid);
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
        QJsonObject container = doc.object()[QStringLiteral("MediaContainer")].toObject();
        QJsonArray templates = container[QStringLiteral("SubscriptionTemplate")].toArray();
        callback(true, {}, PlexClient::normalizeMediaArray(templates));
    });
}

void PlexClient::createSubscription(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QUrlQuery &params, SectionsCallback callback) {
    QUrl url = resolvePmsUrl(baseUrl, QStringLiteral("/media/subscriptions"));
    url.setQuery(params);
    auto req = buildRequest(url, token);
    auto *reply = nam->post(req, QByteArray());

    connect(reply, &QNetworkReply::finished, this, [reply, callback]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            QString error = reply->errorString();
            const int status = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
            if (status == 409)
                error = QStringLiteral("Recording already exists");
            else if (status > 0)
                error += QStringLiteral(" (HTTP %1)").arg(status);
            callback(false, error, {});
            return;
        }
        QJsonDocument doc = QJsonDocument::fromJson(reply->readAll());
        QJsonObject container = doc.object()[QStringLiteral("MediaContainer")].toObject();
        QJsonArray subs = container[QStringLiteral("MediaSubscription")].toArray();
        callback(true, {}, PlexClient::normalizeMediaArray(subs));
    });
}

void PlexClient::deleteSubscription(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &subscriptionId, SimpleCallback callback) {
    if (subscriptionId.isEmpty()) {
        callback(false, QStringLiteral("Missing subscription ID"));
        return;
    }
    QUrl url = resolvePmsUrl(baseUrl, QStringLiteral("/media/subscriptions/") + subscriptionId);
    auto req = buildRequest(url, token);
    auto *reply = nam->deleteResource(req);

    connect(reply, &QNetworkReply::finished, this, [reply, callback]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            callback(false, reply->errorString());
            return;
        }
        callback(true, {});
    });
}

void PlexClient::cancelGrabOperation(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &operationId, SimpleCallback callback) {
    if (operationId.isEmpty()) {
        callback(false, QStringLiteral("Missing operation ID"));
        return;
    }
    QUrl url = resolvePmsUrl(baseUrl, QStringLiteral("/media/grabbers/operations/") + operationId);
    auto req = buildRequest(url, token);
    auto *reply = nam->deleteResource(req);

    connect(reply, &QNetworkReply::finished, this, [reply, callback]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            callback(false, reply->errorString());
            return;
        }
        callback(true, {});
    });
}

void PlexClient::reloadDvrGuide(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &dvrId, SimpleCallback callback) {
    if (dvrId.isEmpty()) {
        callback(false, QStringLiteral("Missing DVR ID"));
        return;
    }
    QUrl url = resolvePmsUrl(baseUrl, QStringLiteral("/livetv/dvrs/") + dvrId + QStringLiteral("/reloadGuide"));
    auto req = buildRequest(url, token);
    auto *reply = nam->post(req, QByteArray());

    connect(reply, &QNetworkReply::finished, this, [reply, callback]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            callback(false, reply->errorString());
            return;
        }
        callback(true, {});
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
