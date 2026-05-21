#pragma once

#include <QString>
#include <QJsonObject>
#include <QJsonArray>
#include <QVector>

struct MediaServer {
    Q_GADGET
    Q_PROPERTY(QString name MEMBER name)
    Q_PROPERTY(QString uri MEMBER uri)
    Q_PROPERTY(QString machineIdentifier MEMBER machineIdentifier)

public:
    QString name;
    QString uri;
    QString machineIdentifier;

    QJsonObject toJson() const {
        QJsonObject obj;
        obj["name"] = name;
        obj["uri"] = uri;
        obj["machineIdentifier"] = machineIdentifier;
        return obj;
    }

    static MediaServer fromJson(const QJsonObject &obj) {
        return {
            obj["name"].toString(),
            obj["uri"].toString(),
            obj["clientIdentifier"].toString()
        };
    }
};

struct MediaItem {
    Q_GADGET
    Q_PROPERTY(QString ratingKey MEMBER ratingKey)
    Q_PROPERTY(QString title MEMBER title)
    Q_PROPERTY(QString summary MEMBER summary)
    Q_PROPERTY(int year MEMBER year)
    Q_PROPERTY(qint64 durationMs MEMBER durationMs)
    Q_PROPERTY(QString thumb MEMBER thumb)
    Q_PROPERTY(QString art MEMBER art)
    Q_PROPERTY(QString grandparentThumb MEMBER grandparentThumb)
    Q_PROPERTY(QString mediaType MEMBER mediaType)
    Q_PROPERTY(int seasonNumber MEMBER seasonNumber)
    Q_PROPERTY(int episodeNumber MEMBER episodeNumber)
    Q_PROPERTY(QString parentTitle MEMBER parentTitle)
    Q_PROPERTY(QString grandparentTitle MEMBER grandparentTitle)
    Q_PROPERTY(QString parentRatingKey MEMBER parentRatingKey)
    Q_PROPERTY(QString grandparentRatingKey MEMBER grandparentRatingKey)

public:
    QString ratingKey;
    QString title;
    QString tag;
    QString id;
    QString tagKey;
    QString key;
    QString summary;
    int year = 0;
    qint64 durationMs = 0;
    QString thumb;
    QString art;
    QString grandparentThumb;
    QString mediaType;
    int seasonNumber = 0;
    int episodeNumber = 0;
    QString parentTitle;
    QString grandparentTitle;
    QString parentRatingKey;
    QString grandparentRatingKey;
    qint64 viewOffset = 0;
    qint64 viewedAt = 0;
    qint64 lastViewedAt = 0;
    qint64 updatedAt = 0;
    qint64 addedAt = 0;

    QJsonObject toJson() const {
        QJsonObject obj;
        obj["rating_key"] = ratingKey;
        obj["title"] = title;
        obj["summary"] = summary;
        if (!tag.isEmpty()) obj["tag"] = tag;
        if (!id.isEmpty()) obj["id"] = id;
        if (!tagKey.isEmpty()) obj["tagKey"] = tagKey;
        if (!key.isEmpty()) obj["key"] = key;
        if (year) obj["year"] = year;
        if (durationMs) obj["duration_ms"] = durationMs;
        if (!thumb.isEmpty()) obj["thumb"] = thumb;
        if (!art.isEmpty()) obj["art"] = art;
        if (!grandparentThumb.isEmpty()) obj["grandparent_thumb"] = grandparentThumb;
        obj["media_type"] = mediaType;
        if (seasonNumber) obj["season_number"] = seasonNumber;
        if (episodeNumber) obj["episode_number"] = episodeNumber;
        if (!parentTitle.isEmpty()) obj["parent_title"] = parentTitle;
        if (!grandparentTitle.isEmpty()) obj["grandparent_title"] = grandparentTitle;
        if (!parentRatingKey.isEmpty()) obj["parent_rating_key"] = parentRatingKey;
        if (!grandparentRatingKey.isEmpty()) obj["grandparent_rating_key"] = grandparentRatingKey;
        if (viewOffset) obj["viewOffset"] = viewOffset;
        if (viewedAt) obj["viewedAt"] = viewedAt;
        if (lastViewedAt) obj["lastViewedAt"] = lastViewedAt;
        if (updatedAt) obj["updatedAt"] = updatedAt;
        if (addedAt) obj["addedAt"] = addedAt;
        return obj;
    }

    static MediaItem fromJson(const QJsonObject &obj) {
        MediaItem item;
        item.ratingKey = obj["ratingKey"].toString("0");
        item.tag = obj["tag"].toString();
        item.id = obj["id"].toString();
        item.tagKey = obj["tagKey"].toString();
        item.key = obj["key"].toString();
        item.title = obj["title"].toString();
        if (item.title.isEmpty())
            item.title = item.tag.isEmpty() ? QStringLiteral("Untitled") : item.tag;
        item.summary = obj["summary"].toString();
        item.year = obj["year"].toInt();
        item.durationMs = static_cast<qint64>(obj["duration"].toDouble());
        item.thumb = obj["thumb"].toString();
        item.art = obj["art"].toString();
        item.grandparentThumb = obj["grandparentThumb"].toString();
        item.mediaType = obj["type"].toString();
        item.seasonNumber = obj["parentIndex"].toInt();
        item.episodeNumber = obj["index"].toInt();
        item.parentTitle = obj["parentTitle"].toString();
        item.grandparentTitle = obj["grandparentTitle"].toString();
        item.parentRatingKey = obj["parentRatingKey"].toString();
        item.grandparentRatingKey = obj["grandparentRatingKey"].toString();
        item.viewOffset = static_cast<qint64>(obj["viewOffset"].toDouble());
        item.viewedAt = static_cast<qint64>(obj["viewedAt"].toDouble());
        item.lastViewedAt = static_cast<qint64>(obj["lastViewedAt"].toDouble());
        item.updatedAt = static_cast<qint64>(obj["updatedAt"].toDouble());
        item.addedAt = static_cast<qint64>(obj["addedAt"].toDouble());
        return item;
    }
};

struct HubInfo {
    Q_GADGET
    Q_PROPERTY(QString title MEMBER title)
    Q_PROPERTY(QString key MEMBER key)
    Q_PROPERTY(QString hubType MEMBER hubType)
    Q_PROPERTY(int size MEMBER size)
    Q_PROPERTY(QJsonArray items MEMBER itemList)

public:
    QString title;
    QString key;
    QString hubType;
    int size = 0;
    QVector<MediaItem> items;
    QJsonArray itemList;

    QJsonObject toJson() const;
    static HubInfo fromJson(const QJsonObject &obj);
};

struct PlayQueueEntry {
    MediaItem item;
    QString streamUrl;
};

enum class PlaybackState { Playing, Paused, Stopped, Buffering };

struct TimelineState {
    PlaybackState state = PlaybackState::Stopped;
    qint64 positionMs = 0;
    qint64 durationMs = 0;
    QString ratingKey;
};
