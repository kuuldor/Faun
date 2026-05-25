#pragma once

#include <QObject>
#include <QNetworkAccessManager>
#include <QTimer>
#include <QJsonDocument>
#include <QJsonArray>
#include <QJsonObject>
#include <QMap>
#include <QSet>
#include <QVariant>
#include <QtQml/qqmlregistration.h>
#include <QVariantMap>

#include "PlexClient.h"
#include "Models.h"

class AppContext : public QObject {
    Q_OBJECT
    QML_NAMED_ELEMENT(AppState)

    Q_PROPERTY(QString authToken READ authToken WRITE setAuthToken NOTIFY authTokenChanged)
    Q_PROPERTY(QString currentHubJson READ currentHubJson WRITE setCurrentHubJson NOTIFY currentHubJsonChanged)
    Q_PROPERTY(QString hubDataJson READ hubDataJson WRITE setHubDataJson NOTIFY hubDataJsonChanged)
    Q_PROPERTY(QString heroItemJson READ heroItemJson WRITE setHeroItemJson NOTIFY heroItemJsonChanged)
    Q_PROPERTY(QString loginCode READ loginCode WRITE setLoginCode NOTIFY loginCodeChanged)
    Q_PROPERTY(QString loginStatus READ loginStatus WRITE setLoginStatus NOTIFY loginStatusChanged)
    Q_PROPERTY(QString serverUrl READ serverUrl NOTIFY serverUrlChanged)
    Q_PROPERTY(QString serverName READ serverName NOTIFY serverNameChanged)
    Q_PROPERTY(bool verifyServerCertificate READ verifyServerCertificate WRITE setVerifyServerCertificate NOTIFY verifyServerCertificateChanged)
    Q_PROPERTY(QString logLevel READ logLevel WRITE setLogLevel NOTIFY logLevelChanged)
    Q_PROPERTY(QString serversJson READ serversJson WRITE setServersJson NOTIFY serversJsonChanged)
    Q_PROPERTY(QString sectionsJson READ sectionsJson WRITE setSectionsJson NOTIFY sectionsJsonChanged)
    Q_PROPERTY(QString navigationItemsJson READ navigationItemsJson NOTIFY navigationItemsJsonChanged)
    Q_PROPERTY(QString sectionDetailJson READ sectionDetailJson WRITE setSectionDetailJson NOTIFY sectionDetailJsonChanged)
    Q_PROPERTY(QString sectionHubsJson READ sectionHubsJson WRITE setSectionHubsJson NOTIFY sectionHubsJsonChanged)
    Q_PROPERTY(QString providerHubsJson READ providerHubsJson NOTIFY providerHubsJsonChanged)
    Q_PROPERTY(QString sectionCategoriesJson READ sectionCategoriesJson WRITE setSectionCategoriesJson NOTIFY sectionCategoriesJsonChanged)
    Q_PROPERTY(QString sectionFilterOptionsJson READ sectionFilterOptionsJson WRITE setSectionFilterOptionsJson NOTIFY sectionFilterOptionsJsonChanged)
    Q_PROPERTY(QString sectionContentsJson READ sectionContentsJson WRITE setSectionContentsJson NOTIFY sectionContentsJsonChanged)
    Q_PROPERTY(QString itemDetailJson READ itemDetailJson WRITE setItemDetailJson NOTIFY itemDetailJsonChanged)
    Q_PROPERTY(QString itemExtrasJson READ itemExtrasJson WRITE setItemExtrasJson NOTIFY itemExtrasJsonChanged)
    Q_PROPERTY(QString itemRelatedHubsJson READ itemRelatedHubsJson WRITE setItemRelatedHubsJson NOTIFY itemRelatedHubsJsonChanged)
    Q_PROPERTY(QString childrenJson READ childrenJson WRITE setChildrenJson NOTIFY childrenJsonChanged)
    Q_PROPERTY(QString personDetailJson READ personDetailJson WRITE setPersonDetailJson NOTIFY personDetailJsonChanged)
    Q_PROPERTY(QString personMediaJson READ personMediaJson WRITE setPersonMediaJson NOTIFY personMediaJsonChanged)
    Q_PROPERTY(double uiScale READ uiScale WRITE setUiScale NOTIFY uiScaleChanged)
    Q_PROPERTY(QString playbackStreamUrl READ playbackStreamUrl WRITE setPlaybackStreamUrl NOTIFY playbackStreamUrlChanged)
    Q_PROPERTY(QString playbackItemJson READ playbackItemJson WRITE setPlaybackItemJson NOTIFY playbackItemJsonChanged)
    Q_PROPERTY(QString playbackItemChaptersJson READ playbackItemChaptersJson NOTIFY playbackItemChaptersJsonChanged)
    Q_PROPERTY(QString playbackQuality READ playbackQuality NOTIFY playbackQualityChanged)
    Q_PROPERTY(QString playbackQualityOptionsJson READ playbackQualityOptionsJson NOTIFY playbackQualityOptionsJsonChanged)
    Q_PROPERTY(QString playbackAudioStreamId READ playbackAudioStreamId NOTIFY playbackAudioStreamIdChanged)
    Q_PROPERTY(QString playbackSubtitleStreamId READ playbackSubtitleStreamId NOTIFY playbackSubtitleStreamIdChanged)
    Q_PROPERTY(QString playQueueJson READ playQueueJson NOTIFY playQueueJsonChanged)
    Q_PROPERTY(int playQueueIndex READ playQueueIndex NOTIFY playQueueIndexChanged)
    Q_PROPERTY(bool hasPreviousQueueItem READ hasPreviousQueueItem NOTIFY playQueueIndexChanged)
    Q_PROPERTY(bool hasNextQueueItem READ hasNextQueueItem NOTIFY playQueueIndexChanged)
    Q_PROPERTY(QString searchResultsJson READ searchResultsJson WRITE setSearchResultsJson NOTIFY searchResultsJsonChanged)
    Q_PROPERTY(qint64 resumeOffsetMs READ resumeOffsetMs NOTIFY resumeOffsetMsChanged)
    Q_PROPERTY(bool playbackResumePending READ playbackResumePending NOTIFY playbackResumePendingChanged)
    Q_PROPERTY(QString toastMessage READ toastMessage NOTIFY toastMessageChanged)
    Q_PROPERTY(QString recordingOptionsJson READ recordingOptionsJson NOTIFY recordingOptionsJsonChanged)

public:
    explicit AppContext(QObject *parent = nullptr);

    QString authToken() const { return m_authToken; }
    QString currentHubJson() const { return m_currentHubJson; }
    QString hubDataJson() const { return m_hubDataJson; }
    QString heroItemJson() const { return m_heroItemJson; }
    QString loginCode() const { return m_loginCode; }
    QString loginStatus() const { return m_loginStatus; }
    QString serverUrl() const { return m_serverUrl; }
    QString serverName() const { return m_serverName; }
    bool verifyServerCertificate() const { return m_verifyServerCertificate; }
    QString logLevel() const { return m_logLevel; }
    QString serversJson() const { return m_serversJson; }
    QString sectionsJson() const { return m_sectionsJson; }
    QString navigationItemsJson() const { return m_navigationItemsJson; }
    QString sectionDetailJson() const { return m_sectionDetailJson; }
    QString sectionHubsJson() const { return m_sectionHubsJson; }
    QString providerHubsJson() const { return m_providerHubsJson; }
    QString sectionCategoriesJson() const { return m_sectionCategoriesJson; }
    QString sectionFilterOptionsJson() const { return m_sectionFilterOptionsJson; }
    QString sectionContentsJson() const { return m_sectionContentsJson; }
    QString itemDetailJson() const { return m_itemDetailJson; }
    QString itemExtrasJson() const { return m_itemExtrasJson; }
    QString itemRelatedHubsJson() const { return m_itemRelatedHubsJson; }
    QString childrenJson() const { return m_childrenJson; }
    QString personDetailJson() const { return m_personDetailJson; }
    QString personMediaJson() const { return m_personMediaJson; }
    double uiScale() const { return m_uiScale; }
    QString playbackStreamUrl() const { return m_playbackStreamUrl; }
    QString playbackItemJson() const { return m_playbackItemJson; }
    QString playbackItemChaptersJson() const { return m_playbackItemChaptersJson; }
    QString playbackQuality() const { return m_playbackQuality; }
    QString playbackQualityOptionsJson() const { return m_playbackQualityOptionsJson; }
    QString playbackAudioStreamId() const { return m_playbackAudioStreamId; }
    QString playbackSubtitleStreamId() const { return m_playbackSubtitleStreamId; }
    QString playQueueJson() const { return m_playQueueJson; }
    int playQueueIndex() const { return m_playQueueIndex; }
    bool hasPreviousQueueItem() const { return m_playQueueIndex > 0; }
    bool hasNextQueueItem() const { return m_playQueueIndex >= 0 && m_playQueueIndex + 1 < m_playQueue.size(); }
    QString searchResultsJson() const { return m_searchResultsJson; }
    qint64 resumeOffsetMs() const { return m_resumeOffsetMs; }
    bool playbackResumePending() const { return m_playbackResumePending; }
    QString toastMessage() const { return m_toastMessage; }
    QString recordingOptionsJson() const { return m_recordingOptionsJson; }

    void setAuthToken(const QString &v);
    void setCurrentHubJson(const QString &v);
    void setHubDataJson(const QString &v);
    void setHeroItemJson(const QString &v);
    void setLoginCode(const QString &v);
    void setLoginStatus(const QString &v);
    void setVerifyServerCertificate(bool v);
    void setLogLevel(const QString &v);
    void setServersJson(const QString &v);
    void setSectionsJson(const QString &v);
    void setSectionDetailJson(const QString &v);
    void setSectionHubsJson(const QString &v);
    void setSectionCategoriesJson(const QString &v);
    void setSectionFilterOptionsJson(const QString &v);
    void setSectionContentsJson(const QString &v);
    void setItemDetailJson(const QString &v);
    void setItemExtrasJson(const QString &v);
    void setItemRelatedHubsJson(const QString &v);
    void setChildrenJson(const QString &v);
    void setPersonDetailJson(const QString &v);
    void setPersonMediaJson(const QString &v);
    void setUiScale(double v);
    void setPlaybackStreamUrl(const QString &v);
    void setPlaybackItemJson(const QString &v);
    void setSearchResultsJson(const QString &v);
    void setResumeOffsetMs(qint64 v);
    void setPlaybackResumePending(bool v);

    Q_INVOKABLE void startDeviceLogin();
    Q_INVOKABLE void trySavedAuth();
    Q_INVOKABLE void pollDeviceLogin();
    Q_INVOKABLE void refreshHubs();
    Q_INVOKABLE void refreshSections();
    Q_INVOKABLE void browseSection(const QString &sectionKey);
    Q_INVOKABLE void browseSectionContent(const QString &sectionKey, const QString &contentKey);
    Q_INVOKABLE void browseProviderContent(const QString &pageKey, const QString &contentKey);
    Q_INVOKABLE void browseProviderHubs(const QString &pageKey, const QString &hubKey);
    Q_INVOKABLE void browseLiveTvChannels(const QString &pageKey, const QString &providerIdentifier);
    Q_INVOKABLE void browseLiveTvGuide(const QString &pageKey, const QString &providerIdentifier, qint64 beginsAt, qint64 endsAt);
    Q_INVOKABLE void prepareLiveTvChannelPlayback(const QString &providerIdentifier, const QVariant &channel);
    Q_INVOKABLE void fetchSectionFilterOptions(const QString &filterKey);
    Q_INVOKABLE void showItemDetail(const QString &ratingKey);
    Q_INVOKABLE void browseChildren(const QString &ratingKey);
    Q_INVOKABLE void browsePlaylistItems(const QString &playlistKey);
    Q_INVOKABLE void browseFlattenedPhotoChildren(const QString &ratingKey);
    Q_INVOKABLE void showPersonDetail(const QVariantMap &person);
    Q_INVOKABLE QString childrenDataJson(const QString &key) const;
    Q_INVOKABLE QString sectionDataJson(const QString &sectionKey) const;
    Q_INVOKABLE void fetchServers();
    Q_INVOKABLE void connectServerUrl(const QString &serverUrl);
    Q_INVOKABLE void connectDiscoveredServer(const QString &serverUrl, const QString &serverName);
    Q_INVOKABLE void selectHub(int hubIndex);
    Q_INVOKABLE void preparePlayback(const QString &ratingKey, bool resumeFromOffset = true);
    Q_INVOKABLE void clearResumeOffset();
    Q_INVOKABLE void commitResumePlayback(bool fromBeginning);
    Q_INVOKABLE void prepareCollectionPlayback(const QString &ratingKey);
    Q_INVOKABLE void prepareArtistPlayback(const QString &artistKey);
    Q_INVOKABLE void preparePlaylistPlayback(const QString &playlistKey);
    Q_INVOKABLE void prepareFolderPlayback(const QString &contentKey);
    Q_INVOKABLE void preparePlaybackFromItems(const QString &ratingKey, const QVariant &items);
    Q_INVOKABLE void playQueuePrevious();
    Q_INVOKABLE void playQueueNext();
    Q_INVOKABLE void playQueueAt(int index);
    Q_INVOKABLE void removePlayQueueItem(int index);
    Q_INVOKABLE void movePlayQueueItem(int from, int to);
    Q_INVOKABLE void clearPlayQueue();
    Q_INVOKABLE void setPlaybackQuality(const QString &quality);
    Q_INVOKABLE void selectPlaybackAudioStream(const QString &plexStreamId, const QString &mpvTrackId = {}, qint64 timeMs = 0, qint64 durationMs = 0);
    Q_INVOKABLE void selectPlaybackSubtitleStream(const QString &plexStreamId, const QString &mpvTrackId = {}, qint64 timeMs = 0, qint64 durationMs = 0);
    Q_INVOKABLE void reportTimeline(const QString &state, qint64 timeMs, qint64 durationMs, bool continuing = false);
    Q_INVOKABLE void scrobble();
    Q_INVOKABLE void unscrobble();
    Q_INVOKABLE void markWatched(const QString &ratingKey);
    Q_INVOKABLE void markUnwatched(const QString &ratingKey);
    Q_INVOKABLE void performSearch(const QString &query);
    Q_INVOKABLE void showToast(const QString &message);
    Q_INVOKABLE void clearToastMessage();
    Q_INVOKABLE void browseDvrSchedule(const QString &pageKey, const QString &providerIdentifier);
    Q_INVOKABLE void browseDvrRecordings(const QString &pageKey, const QString &providerIdentifier);
    Q_INVOKABLE void requestRecordingOptions(const QString &programJson);
    Q_INVOKABLE void createRecording(int optionIndex);
    Q_INVOKABLE void cancelScheduledRecording(const QString &operationId);
    Q_INVOKABLE void deleteSubscription(const QString &subscriptionId);
    Q_INVOKABLE void reloadDvrGuide(const QString &providerIdentifier);

signals:
    void authTokenChanged();
    void currentHubJsonChanged();
    void hubDataJsonChanged();
    void heroItemJsonChanged();
    void loginCodeChanged();
    void loginStatusChanged();
    void serverUrlChanged();
    void serverNameChanged();
    void verifyServerCertificateChanged();
    void logLevelChanged();
    void serversJsonChanged();
    void sectionsJsonChanged();
    void navigationItemsJsonChanged();
    void sectionDetailJsonChanged();
    void sectionHubsJsonChanged();
    void providerHubsJsonChanged();
    void sectionCategoriesJsonChanged();
    void sectionFilterOptionsJsonChanged();
    void sectionContentsJsonChanged();
    void itemDetailJsonChanged();
    void itemExtrasJsonChanged();
    void itemRelatedHubsJsonChanged();
    void childrenJsonChanged();
    void personDetailJsonChanged();
    void personMediaJsonChanged();
    void uiScaleChanged();
    void playbackStreamUrlChanged();
    void playbackItemJsonChanged();
    void playbackItemChaptersJsonChanged();
    void playbackQualityChanged();
    void playbackQualityOptionsJsonChanged();
    void playbackAudioStreamIdChanged();
    void playbackSubtitleStreamIdChanged();
    void playQueueJsonChanged();
    void playQueueIndexChanged();
    void searchResultsJsonChanged();
    void resumeOffsetMsChanged();
    void playbackResumePendingChanged();
    void toastMessageChanged();
    void recordingOptionsJsonChanged();

private:
    void setServerUrl(const QString &v);
    void setServerName(const QString &v);
    void setManualServerUrl(bool v);
    void applyServerConnection(const QString &serverUrl, const QString &serverName, bool manual);
    void clearServerConnection();
    bool findAvailableServerByUrl(const QString &serverUrl, MediaServer *match) const;
    void setAvailableServers(const QVector<MediaServer> &servers);
    bool selectSavedOrFallbackServer(const QVector<MediaServer> &servers);
    bool selectFallbackServer();
    void autoSelectServer(const QVector<MediaServer> &servers);
    void fetchHubsForCurrentServer();
    void fetchItemDiscoveryData(const QString &ratingKey, quint64 requestSerial);
    void setPlayQueueJson(const QString &v);
    void setPlayQueueIndexValue(int v);
    void setPlaybackQualityOptionsJson(const QString &v);
    void setPlaybackAudioStreamId(const QString &v);
    void setPlaybackSubtitleStreamId(const QString &v);
    void setQueueAndPlay(const QJsonArray &queue, int index);
    void loadQueueItem(int index);
    void prepareCollectionPlaybackFromItem(const QString &ratingKey);
    QString streamUrlForPartKey(const QString &partKey) const;
    QString streamUrlForLiveTvItem(const QJsonObject &item) const;
    QString streamUrlForPlaybackItem(const QJsonObject &item, const QString &quality) const;
    QString currentPlaybackPartId() const;
    void reloadCurrentPlaybackStream();
    QJsonArray qualityOptionsForItem(const QJsonObject &item) const;
    void setWatchedState(const QString &ratingKey, bool watched);
    void showToastMessage(const QString &message);
    void setNavigationItemsJson(const QString &v);
    void setProviderHubsJson(const QString &v);
    void invalidateDvrCache();
    QJsonArray subscriptionsFromTemplate(const QJsonArray &templates) const;


    QString m_authToken;
    QString m_currentHubJson{"{}"};
    QString m_hubDataJson{"[]"};
    QString m_heroItemJson{"{}"};
    QString m_loginCode;
    QString m_loginStatus{"Not logged in"};
    QString m_serverUrl;
    QString m_serverName;
    bool m_verifyServerCertificate = true;
    QString m_logLevel{"info"};
    QString m_serversJson{"[]"};
    QString m_sectionsJson{"[]"};
    QString m_navigationItemsJson{"[]"};
    QString m_sectionDetailJson{"{}"};
    QString m_sectionHubsJson{"[]"};
    QString m_providerHubsJson{"[]"};
    QString m_sectionCategoriesJson{"[]"};
    QString m_sectionFilterOptionsJson{"[]"};
    QString m_sectionContentsJson{"[]"};
    QString m_itemDetailJson{"{}"};
    QString m_itemExtrasJson{"[]"};
    QString m_itemRelatedHubsJson{"[]"};
    QString m_childrenJson{"[]"};
    QString m_personDetailJson{"{}"};
    QString m_personMediaJson{"[]"};
    double m_uiScale = 1.0;
    QString m_playbackStreamUrl;
    QString m_playbackQuality{"original"};
    QString m_playbackQualityOptionsJson{"[]"};
    QString m_playbackAudioStreamId;
    QString m_playbackSubtitleStreamId{"0"};
    QString m_transcodeSessionId;
    QString m_playbackSessionId;
    qint64 m_resumeOffsetMs = 0;
    bool m_playbackResumePending = false;
    QString m_pendingResumeStreamUrl;
    bool m_suppressResume = false;
    QJsonObject m_currentPlaybackItem;
    QString m_playbackItemJson{"{}"};
    QString m_playbackItemChaptersJson{"[]"};
    QString m_playQueueJson{"[]"};
    QJsonArray m_playQueue;
    int m_playQueueIndex = -1;
    quint64 m_itemDetailRequestSerial = 0;
    quint64 m_playbackRequestSerial = 0;
    quint64 m_childrenRequestSerial = 0;
    QString m_toastMessage;

    qint64 m_pinId = 0;
    bool m_loginInFlight = false;
    bool m_manualServerUrl = false;
    QNetworkAccessManager *m_nam;
    PlexClient *m_client;
    QVector<MediaServer> m_availableServers;
    QSet<QString> m_hubAttemptedServerUrls;
    QVector<HubInfo> m_hubs;
    QMap<QString, QJsonArray> m_sectionCache;
    QMap<QString, QJsonArray> m_sectionFilterOptionsCache;
    QString m_currentSectionKey;
    QString m_currentSectionContentCacheKey;
    QMap<QString, QJsonArray> m_childrenCache;
    QString m_searchResultsJson{"[]"};
    QString m_recordingOptionsJson{"[]"};
    QJsonArray m_recordingTemplateData;
    QJsonObject m_recordingProgram;
};
