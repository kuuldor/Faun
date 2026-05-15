#include "AppContext.h"
#include <QRegularExpression>
#include <QSettings>
#include <QString>
#include <QSslError>
#include <QUrlQuery>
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
    if (item["rating_key"].toString().isEmpty() && !item["ratingKey"].toString().isEmpty())
        item["rating_key"] = item["ratingKey"].toString();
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

bool isPlayableQueueItem(const QJsonObject &item) {
    const QString kind = item["item_kind"].toString();
    return (kind == "playable" || kind == "photo" || itemSubtype(item) == "photo") && !itemRatingKey(item).isEmpty();
}

bool currentSectionContentsHaveItems(const QString &json) {
    const auto doc = QJsonDocument::fromJson(json.toUtf8());
    return doc.isArray() && !doc.array().isEmpty();
}

QString serversToJson(const QVector<MediaServer> &servers) {
    QJsonArray arr;
    for (const auto &s : servers)
        arr.append(s.toJson());
    return QString::fromUtf8(QJsonDocument(arr).toJson(QJsonDocument::Compact));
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
void AppContext::setServersJson(const QString &v) { if (m_serversJson != v) { m_serversJson = v; emit serversJsonChanged(); } }
void AppContext::setSectionsJson(const QString &v) { if (m_sectionsJson != v) { m_sectionsJson = v; emit sectionsJsonChanged(); } }
void AppContext::setSectionDetailJson(const QString &v) { if (m_sectionDetailJson != v) { m_sectionDetailJson = v; emit sectionDetailJsonChanged(); } }
void AppContext::setSectionHubsJson(const QString &v) { if (m_sectionHubsJson != v) { m_sectionHubsJson = v; emit sectionHubsJsonChanged(); } }
void AppContext::setSectionCategoriesJson(const QString &v) { if (m_sectionCategoriesJson != v) { m_sectionCategoriesJson = v; emit sectionCategoriesJsonChanged(); } }
void AppContext::setSectionFilterOptionsJson(const QString &v) { if (m_sectionFilterOptionsJson != v) { m_sectionFilterOptionsJson = v; emit sectionFilterOptionsJsonChanged(); } }
void AppContext::setSectionContentsJson(const QString &v) { if (m_sectionContentsJson != v) { m_sectionContentsJson = v; emit sectionContentsJsonChanged(); } }
void AppContext::setItemDetailJson(const QString &v) { if (m_itemDetailJson != v) { m_itemDetailJson = v; emit itemDetailJsonChanged(); } }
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
    setSectionDetailJson("{}");
    setSectionHubsJson("[]");
    setSectionCategoriesJson("[]");
    setSectionFilterOptionsJson("[]");

    m_client->fetchSectionDetails(m_nam, m_serverUrl, m_authToken, sectionKey, [this](bool ok, const QString &error, const QJsonObject &details) {
        if (ok) {
            setSectionDetailJson(QString::fromUtf8(QJsonDocument(details).toJson(QJsonDocument::Compact)));
        } else {
            qWarning("Failed to fetch section details: %s", qPrintable(error));
        }
    });

    m_client->fetchSectionHubs(m_nam, m_serverUrl, m_authToken, sectionKey, [this](bool ok, const QString &error, const QVector<HubInfo> &hubs) {
        if (ok) {
            QJsonArray arr;
            for (const auto &h : hubs)
                arr.append(h.toJson());
            setSectionHubsJson(QString::fromUtf8(QJsonDocument(arr).toJson(QJsonDocument::Compact)));
        } else {
            qWarning("Failed to fetch section hubs: %s", qPrintable(error));
        }
    });

    m_client->fetchSectionCategories(m_nam, m_serverUrl, m_authToken, sectionKey, [this](bool ok, const QString &error, const QJsonArray &categories) {
        if (ok) {
            setSectionCategoriesJson(QString::fromUtf8(QJsonDocument(categories).toJson(QJsonDocument::Compact)));
        } else {
            qWarning("Failed to fetch section categories: %s", qPrintable(error));
        }
    });

    if (m_sectionCache.contains(sectionKey)) {
        setSectionContentsJson(QString::fromUtf8(QJsonDocument(m_sectionCache[sectionKey]).toJson(QJsonDocument::Compact)));
        return;
    }
    m_client->fetchSectionContents(m_nam, m_serverUrl, m_authToken, sectionKey, [this, sectionKey](bool ok, const QString &, const QJsonArray &contents) {
        if (ok) {
            m_sectionCache[sectionKey] = contents;
            setSectionContentsJson(QString::fromUtf8(QJsonDocument(contents).toJson(QJsonDocument::Compact)));
        }
    });
}

void AppContext::browseSectionContent(const QString &sectionKey, const QString &contentKey) {
    if (m_authToken.isEmpty() || m_serverUrl.isEmpty()) return;
    const QString cacheKey = sectionKey + "|" + contentKey;
    if (m_sectionCache.contains(cacheKey)) {
        m_currentSectionContentCacheKey = cacheKey;
        setSectionContentsJson(QString::fromUtf8(QJsonDocument(m_sectionCache[cacheKey]).toJson(QJsonDocument::Compact)));
        return;
    }
    setSectionContentsJson("[]");

    const QString photoFlatPrefix = QStringLiteral("/__faun/photo-flat/");
    if (contentKey.startsWith(photoFlatPrefix)) {
        const QString photoSectionKey = contentKey.mid(photoFlatPrefix.size()).section('?', 0, 0);
        const QString albumsKey = QStringLiteral("/library/sections/") + photoSectionKey + QStringLiteral("/all");
        m_client->fetchSectionContentsByKey(m_nam, m_serverUrl, m_authToken, albumsKey, [this, cacheKey](bool ok, const QString &error, const QJsonArray &albums) {
            if (!ok) {
                qWarning("Failed to fetch photo albums for flat photo view: %s", qPrintable(error));
                return;
            }

            auto index = std::make_shared<int>(0);
            auto photos = std::make_shared<QJsonArray>();
            auto fetchNext = std::make_shared<std::function<void()>>();

            *fetchNext = [this, cacheKey, albums, index, photos, fetchNext]() {
                while (*index < albums.size()) {
                    const QJsonObject album = albums.at((*index)++).toObject();
                    const QString albumKey = itemRatingKey(album);
                    if (albumKey.isEmpty())
                        continue;

                    m_client->fetchChildren(m_nam, m_serverUrl, m_authToken, albumKey, [this, cacheKey, albums, index, photos, fetchNext](bool childrenOk, const QString &, const QJsonArray &children) {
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
                m_currentSectionContentCacheKey = cacheKey;
                setSectionContentsJson(QString::fromUtf8(QJsonDocument(*photos).toJson(QJsonDocument::Compact)));
            };

            (*fetchNext)();
        });
        return;
    }

    m_client->fetchSectionContentsByKey(m_nam, m_serverUrl, m_authToken, contentKey, [this, cacheKey](bool ok, const QString &error, const QJsonArray &contents) {
        if (ok) {
            if (contents.isEmpty() && cacheKey == m_currentSectionContentCacheKey && currentSectionContentsHaveItems(m_sectionContentsJson)) {
                qWarning("Ignoring empty section content refresh for current key: %s", qPrintable(cacheKey));
                return;
            }
            m_sectionCache[cacheKey] = contents;
            m_currentSectionContentCacheKey = cacheKey;
            setSectionContentsJson(QString::fromUtf8(QJsonDocument(contents).toJson(QJsonDocument::Compact)));
        } else {
            qWarning("Failed to fetch section content: %s", qPrintable(error));
        }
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
    setItemDetailJson("{}");
    m_client->fetchItemDetails(m_nam, m_serverUrl, m_authToken, ratingKey, [this](bool ok, const QString &, const QJsonArray &metadata) {
        if (ok && !metadata.isEmpty())
            setItemDetailJson(QString::fromUtf8(QJsonDocument(metadata.first().toObject()).toJson(QJsonDocument::Compact)));
    });
}

void AppContext::browseChildren(const QString &ratingKey) {
    if (m_authToken.isEmpty() || m_serverUrl.isEmpty()) return;
    setChildrenJson("[]");
    m_client->fetchChildren(m_nam, m_serverUrl, m_authToken, ratingKey, [this, ratingKey](bool ok, const QString &, const QJsonArray &children) {
        if (ok) {
            m_childrenCache[ratingKey] = children;
            setChildrenJson(QString::fromUtf8(QJsonDocument(children).toJson(QJsonDocument::Compact)));
        }
    });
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
        m_client->fetchChildren(m_nam, m_serverUrl, m_authToken, ratingKey, [this](bool ok, const QString &, const QJsonArray &children) {
            if (ok)
                setPersonMediaJson(QString::fromUtf8(QJsonDocument(children).toJson(QJsonDocument::Compact)));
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
            qDebug().noquote() << "Person detail payload:" << payload;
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
        if (ok)
            setSectionsJson(QString::fromUtf8(QJsonDocument(sections).toJson(QJsonDocument::Compact)));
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
    if (m_playbackStreamUrl != v) { m_playbackStreamUrl = v; emit playbackStreamUrlChanged(); }
}

void AppContext::setPlaybackItemJson(const QString &v) {
    if (m_playbackItemJson != v) { m_playbackItemJson = v; emit playbackItemJsonChanged(); }
}

void AppContext::setSearchResultsJson(const QString &v) {
    if (m_searchResultsJson != v) { m_searchResultsJson = v; emit searchResultsJsonChanged(); }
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
    url.setQuery(query);
    return url.toString();
}

void AppContext::preparePlayback(const QString &ratingKey) {
    if (m_authToken.isEmpty() || m_serverUrl.isEmpty()) return;
    setPlaybackStreamUrl("");
    const quint64 requestSerial = ++m_playbackRequestSerial;

    m_client->fetchItemDetails(m_nam, m_serverUrl, m_authToken, ratingKey, [this, ratingKey, requestSerial](bool ok, const QString &, const QJsonArray &metadata) {
        if (requestSerial != m_playbackRequestSerial)
            return;
        if (!ok || metadata.isEmpty()) return;

        QJsonObject item = normalizeQueueItem(metadata.first().toObject());
        const QString parentKey = item["parent_rating_key"].toString();
        const QString subtype = itemSubtype(item);

        if (isPlayableQueueItem(item) && !parentKey.isEmpty()) {
            m_client->fetchChildren(m_nam, m_serverUrl, m_authToken, parentKey, [this, item, subtype, requestSerial](bool childrenOk, const QString &, const QJsonArray &children) {
                if (requestSerial != m_playbackRequestSerial)
                    return;

                QJsonArray queue;
                int selectedIndex = -1;
                const QString selectedKey = item["rating_key"].toString();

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

    qDebug() << "preparePlaybackFromItems: queue:" << queue.size() << "selectedIndex:" << selectedIndex;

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

void AppContext::preparePlaybackFromItems(const QString &ratingKey, const QVariant &items) {
    QJsonArray candidates;
    if (items.typeId() == QMetaType::QString) {
        candidates = QJsonDocument::fromJson(items.toString().toUtf8()).array();
    } else {
        candidates = QJsonValue::fromVariant(items).toArray();
    }
    if (ratingKey.isEmpty() || candidates.isEmpty()) {
        qDebug() << "preparePlaybackFromItems: empty, falling back to preparePlayback";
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
        qDebug() << "preparePlaybackFromItems: selectedIndex -1, falling back";
        preparePlayback(ratingKey);
        return;
    }

    qDebug() << "preparePlaybackFromItems: setting queue and playing";
    ++m_playbackRequestSerial;
    setPlaybackStreamUrl("");
    setQueueAndPlay(queue, selectedIndex);
}

void AppContext::setQueueAndPlay(const QJsonArray &queue, int index) {
    m_playQueue = queue;
    setPlayQueueJson(QString::fromUtf8(QJsonDocument(queue).toJson(QJsonDocument::Compact)));
    emit playQueueIndexChanged();
    loadQueueItem(index);
}

void AppContext::loadQueueItem(int index) {
    if (index < 0 || index >= m_playQueue.size())
        return;

    const QJsonObject queueItem = m_playQueue.at(index).toObject();
    const QString ratingKey = queueItem["rating_key"].toString();
    if (ratingKey.isEmpty())
        return;

    const quint64 requestSerial = ++m_playbackRequestSerial;
    setPlayQueueIndexValue(index);
    setPlaybackStreamUrl("");

    m_client->fetchItemDetails(m_nam, m_serverUrl, m_authToken, ratingKey, [this, requestSerial](bool ok, const QString &, const QJsonArray &metadata) {
        if (requestSerial != m_playbackRequestSerial)
            return;
        if (!ok || metadata.isEmpty())
            return;

        QJsonObject item = metadata.first().toObject();
        setPlaybackItemJson(QString::fromUtf8(QJsonDocument(item).toJson(QJsonDocument::Compact)));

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
                setPlaybackStreamUrl(url);
            }
            return;
        }

        const QJsonArray parts = media.first().toObject()["Part"].toArray();
        if (parts.isEmpty()) {
            qDebug() << "loadQueueItem: no Parts";
            return;
        }

        const QString partKey = parts.first().toObject()["key"].toString();
        const QString streamUrl = streamUrlForPartKey(partKey);
        if (!streamUrl.isEmpty())
            setPlaybackStreamUrl(streamUrl);
    });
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
    if (index >= 0 && index < m_playQueue.size() && index != m_playQueueIndex)
        loadQueueItem(index);
}

void AppContext::clearPlayQueue() {
    ++m_playbackRequestSerial;
    m_playQueue = {};
    setPlayQueueJson("[]");
    setPlayQueueIndexValue(-1);
    setPlaybackStreamUrl("");
    setPlaybackItemJson("{}");
}

void AppContext::reportTimeline(const QString &state, qint64 timeMs, qint64 durationMs) {
    if (m_authToken.isEmpty() || m_serverUrl.isEmpty()) return;

    QString base = m_serverUrl;
    while (base.endsWith('/')) base.chop(1);

    QUrl url(base + "/:/timeline");
    QUrlQuery query;
    query.addQueryItem("state", state);
    query.addQueryItem("time", QString::number(timeMs));
    query.addQueryItem("duration", QString::number(durationMs));
    query.addQueryItem("X-Plex-Token", m_authToken);
    url.setQuery(query);

    QNetworkRequest req(url);
    req.setHeader(QNetworkRequest::ContentTypeHeader, "application/x-www-form-urlencoded");

    auto *reply = m_nam->post(req, QByteArray());
    connect(reply, &QNetworkReply::finished, reply, &QNetworkReply::deleteLater);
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
            return;
        }
        QJsonArray arr;
        for (const auto &h : hubs)
            arr.append(h.toJson());
        setSearchResultsJson(QString::fromUtf8(QJsonDocument(arr).toJson(QJsonDocument::Compact)));
    });
}
