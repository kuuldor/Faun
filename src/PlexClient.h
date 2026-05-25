#pragma once

#include <QObject>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QJsonDocument>
#include <QJsonObject>
#include <QJsonArray>
#include <QUrlQuery>
#include <functional>

#include "Models.h"

class PlexClient : public QObject {
    Q_OBJECT
public:
    static constexpr const char *CLIENT_ID = "faun-desktop";
    static constexpr const char *PRODUCT = "Faun";
    static constexpr const char *VERSION = "0.1.0";
    static constexpr const char *PLATFORM = "Desktop";
    static constexpr const char *DEVICE = "Faun";

    using Callback = std::function<void(bool ok, const QString &error)>;
    using SimpleCallback = std::function<void(bool ok, const QString &error)>;
    using PinCallback = std::function<void(bool ok, const QString &error, qint64 id, const QString &code, const QString &authToken)>;
    using ServersCallback = std::function<void(bool ok, const QString &error, const QVector<MediaServer> &servers)>;
    using HubsCallback = std::function<void(bool ok, const QString &error, const QVector<HubInfo> &hubs)>;
    using HubCallback = std::function<void(bool ok, const QString &error, const HubInfo &hub)>;
    using SectionsCallback = std::function<void(bool ok, const QString &error, const QJsonArray &sections)>;
    using ObjectCallback = std::function<void(bool ok, const QString &error, const QJsonObject &object)>;

    explicit PlexClient(QObject *parent = nullptr) : QObject(parent) {}

    void requestPin(QNetworkAccessManager *nam, PinCallback callback);
    void checkPin(QNetworkAccessManager *nam, qint64 pinId, PinCallback callback);
    void fetchResources(QNetworkAccessManager *nam, const QString &token, ServersCallback callback);
    void fetchMediaProviders(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, SectionsCallback callback);
    void fetchHubs(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, HubsCallback callback);
    void fetchHubsByKey(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &hubKey, HubsCallback callback);
    void fetchHub(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &hubKey, HubCallback callback);
    void fetchLibrarySections(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, SectionsCallback callback);
    void fetchSectionDetails(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &sectionKey, ObjectCallback callback);
    void fetchSectionHubs(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &sectionKey, HubsCallback callback);
    void fetchSectionCategories(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &sectionKey, SectionsCallback callback);
    void fetchSectionFilterOptions(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &filterKey, SectionsCallback callback);
    void fetchSectionContents(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &sectionKey, SectionsCallback callback);
    void fetchSectionContentsByKey(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &contentKey, SectionsCallback callback);
    void fetchLiveTvChannels(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &providerIdentifier, SectionsCallback callback);
    void fetchLiveTvGuide(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &providerIdentifier, qint64 beginsAt, qint64 endsAt, SectionsCallback callback);
    void tuneLiveTvChannel(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &dvrId, const QString &channelIdentifier, SectionsCallback callback);
    void fetchSubscriptions(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, bool includeGrabs, bool includeStorage, SectionsCallback callback);
    void fetchScheduledRecordings(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, SectionsCallback callback);
    void fetchSubscriptionTemplate(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &guid, SectionsCallback callback);
    void createSubscription(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QUrlQuery &params, SectionsCallback callback);
    void deleteSubscription(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &subscriptionId, SimpleCallback callback);
    void cancelGrabOperation(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &operationId, SimpleCallback callback);
    void reloadDvrGuide(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &dvrId, SimpleCallback callback);
    void fetchItemDetails(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &ratingKey, SectionsCallback callback);
    void fetchItemExtras(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &ratingKey, SectionsCallback callback);
    void fetchRelatedHubs(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &ratingKey, HubsCallback callback);
    void fetchSimilarItems(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &ratingKey, SectionsCallback callback);
    void fetchMetadataTree(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &ratingKey, ObjectCallback callback);
    void fetchChildren(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &ratingKey, SectionsCallback callback);
    void fetchAllLeaves(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &ratingKey, SectionsCallback callback);
    void fetchPlaylistItems(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &playlistKey, SectionsCallback callback);
    void fetchPersonDetails(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &personId, SectionsCallback callback);
    void fetchPersonMedia(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &personId, SectionsCallback callback);
    void fetchSearch(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &query, HubsCallback callback);
    void setPartStreamSelection(QNetworkAccessManager *nam, const QString &baseUrl, const QString &token, const QString &partId, const QString &audioStreamId, const QString &subtitleStreamId, Callback callback);
    QNetworkRequest buildRequest(const QUrl &url, const QString &token = {}) const;

private:
    static MediaItem parseMediaItem(const QJsonObject &obj);
    static HubInfo parseHub(const QJsonObject &obj);
    static QJsonObject normalizeMediaObject(const QJsonObject &obj);
    static QJsonArray normalizeMediaArray(const QJsonArray &arr);
};
