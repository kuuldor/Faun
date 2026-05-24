#include "VideoSurface.h"
#include "Logging.h"

#include <QtOpenGL/QOpenGLFramebufferObject>
#include <QtGui/QOpenGLContext>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QDebug>
#include <QUrlQuery>

#include <mpv/client.h>
#include <mpv/render.h>
#include <mpv/render_gl.h>

namespace {
QString sanitizedUrl(QUrl url) {
    QUrlQuery query(url);
    if (query.hasQueryItem(QStringLiteral("X-Plex-Token")))
        query.removeAllQueryItems(QStringLiteral("X-Plex-Token"));
    url.setQuery(query);
    return url.toString(QUrl::RemoveUserInfo);
}

QJsonValue mpvNodeToJson(const mpv_node *node) {
    if (!node)
        return {};

    switch (node->format) {
    case MPV_FORMAT_STRING:
    case MPV_FORMAT_OSD_STRING:
        return QString::fromUtf8(node->u.string ? node->u.string : "");
    case MPV_FORMAT_FLAG:
        return node->u.flag != 0;
    case MPV_FORMAT_INT64:
        return static_cast<qint64>(node->u.int64);
    case MPV_FORMAT_DOUBLE:
        return node->u.double_;
    case MPV_FORMAT_NODE_ARRAY: {
        QJsonArray arr;
        if (!node->u.list)
            return arr;
        for (int i = 0; i < node->u.list->num; ++i)
            arr.append(mpvNodeToJson(&node->u.list->values[i]));
        return arr;
    }
    case MPV_FORMAT_NODE_MAP: {
        QJsonObject obj;
        if (!node->u.list)
            return obj;
        for (int i = 0; i < node->u.list->num; ++i) {
            const char *key = node->u.list->keys ? node->u.list->keys[i] : nullptr;
            if (key)
                obj.insert(QString::fromUtf8(key), mpvNodeToJson(&node->u.list->values[i]));
        }
        return obj;
    }
    default:
        return {};
    }
}

QString jsonCompact(const QJsonArray &array) {
    return QString::fromUtf8(QJsonDocument(array).toJson(QJsonDocument::Compact));
}

QString mpvErrorString(int code) {
    const char *message = mpv_error_string(code);
    return QString::fromUtf8(message ? message : "Playback error");
}
}

static void onRenderUpdate(void *ctx) {
    VideoSurface *s = static_cast<VideoSurface *>(ctx);
    QMetaObject::invokeMethod(s, "update", Qt::QueuedConnection);
}

static void onMpvWakeup(void *ctx) {
    QMetaObject::invokeMethod(static_cast<VideoSurface *>(ctx), "onMpvEvents", Qt::QueuedConnection);
}

VideoSurface::VideoSurface(QQuickItem *parent)
    : QQuickFramebufferObject(parent)
{
    setMirrorVertically(false);
    setAcceptHoverEvents(true);

    m_mpv = mpv_create();
    mpv_set_option_string(m_mpv, "vo", "libmpv");
    mpv_set_option_string(m_mpv, "gpu-api", "opengl");
    mpv_set_option_string(m_mpv, "hwdec", "auto-safe");
    mpv_set_option_string(m_mpv, "keepaspect", "yes");
    mpv_set_option_string(m_mpv, "ytdl", "no");
    mpv_set_option_string(m_mpv, "audio-channels", "stereo");
    mpv_set_option_string(m_mpv, "msg-level", "all=warn");
    mpv_set_option_string(m_mpv, "demuxer-lavf-probe-info", "yes");
    mpv_request_log_messages(m_mpv, "warn");

    mpv_observe_property(m_mpv, 0, "duration", MPV_FORMAT_DOUBLE);
    mpv_observe_property(m_mpv, 0, "time-pos", MPV_FORMAT_DOUBLE);
    mpv_observe_property(m_mpv, 0, "pause", MPV_FORMAT_FLAG);
    mpv_observe_property(m_mpv, 0, "volume", MPV_FORMAT_DOUBLE);
    mpv_observe_property(m_mpv, 0, "track-list", MPV_FORMAT_NODE);
    mpv_observe_property(m_mpv, 0, "chapter-list", MPV_FORMAT_NODE);
    mpv_observe_property(m_mpv, 0, "aid", MPV_FORMAT_STRING);
    mpv_observe_property(m_mpv, 0, "sid", MPV_FORMAT_STRING);
    mpv_observe_property(m_mpv, 0, "speed", MPV_FORMAT_DOUBLE);
    mpv_observe_property(m_mpv, 0, "paused-for-cache", MPV_FORMAT_FLAG);
    mpv_observe_property(m_mpv, 0, "core-idle", MPV_FORMAT_FLAG);
    mpv_observe_property(m_mpv, 0, "sub-color", MPV_FORMAT_STRING);
    mpv_observe_property(m_mpv, 0, "sub-pos", MPV_FORMAT_INT64);
    mpv_observe_property(m_mpv, 0, "sub-scale", MPV_FORMAT_DOUBLE);

    mpv_set_wakeup_callback(m_mpv, onMpvWakeup, this);
    mpv_initialize(m_mpv);
    m_mpvInitialized = true;
}

VideoSurface::~VideoSurface() {
    if (m_mpvRenderCtx) {
        mpv_render_context_free(m_mpvRenderCtx);
        m_mpvRenderCtx = nullptr;
    }
    if (m_mpv) {
        mpv_set_wakeup_callback(m_mpv, nullptr, nullptr);
        mpv_terminate_destroy(m_mpv);
        m_mpv = nullptr;
    }
}

void VideoSurface::setSource(const QUrl &url) {
    if (m_source == url) {
        return;
    }
    m_source = url;
    emit sourceChanged();

    if (!m_mpv) return;

    if (!url.isValid() || url.isEmpty()) {
        const char *args[] = {"stop", nullptr};
        mpv_command_async(m_mpv, 0, args);
        clearDesiredTracks();
        clearPlaybackState();
        return;
    }

    clearFileMetadata();
    qCInfo(faunPlaybackLog) << "VideoSurface loading source" << sanitizedUrl(url);
    qWarning().noquote() << "VIDEOSURFACE_LOAD_SOURCE_WITH_TOKEN" << url.toString();
    const QByteArray utf8 = url.toString().toUtf8();
    const QByteArray options = loadFileOptions().toUtf8();
    qWarning().noquote() << "MPV_LOADFILE_URL_WITH_TOKEN" << QString::fromUtf8(utf8);
    qWarning().noquote() << "MPV_LOADFILE_OPTIONS" << QString::fromUtf8(options);
    const char *args[] = {"loadfile", utf8.constData(), "replace", "-1", options.constData(), nullptr};
    mpv_command_async(m_mpv, 0, args);
    setErrorText({});
    setLoading(true);
    if (!m_playing) {
        m_playing = true;
        emit playingChanged();
    }
}

void VideoSurface::mpvPlay() {
    if (m_mpv) {
        int pause = 0;
        mpv_set_property_async(m_mpv, 0, "pause", MPV_FORMAT_FLAG, &pause);
        if (!m_playing) {
            m_playing = true;
            emit playingChanged();
        }
    }
}

void VideoSurface::mpvPause() {
    if (m_mpv) {
        int pause = 1;
        mpv_set_property_async(m_mpv, 0, "pause", MPV_FORMAT_FLAG, &pause);
        if (m_playing) {
            m_playing = false;
            emit playingChanged();
        }
    }
}

void VideoSurface::mpvReplay() {
    if (!m_mpv || m_source.isEmpty())
        return;

    const QByteArray utf8 = m_source.toString().toUtf8();
    const QByteArray options = loadFileOptions().toUtf8();
    const char *args[] = {"loadfile", utf8.constData(), "replace", "-1", options.constData(), nullptr};
    mpv_command_async(m_mpv, 0, args);

    if (m_position != 0) {
        m_position = 0;
        emit positionChanged();
    }
    if (!m_playing) {
        m_playing = true;
        emit playingChanged();
    }
}

void VideoSurface::mpvStop() {
    if (m_mpv) {
        const char *args[] = {"stop", nullptr};
        mpv_command_async(m_mpv, 0, args);
    }
    if (!m_source.isEmpty()) {
        m_source = QUrl();
        emit sourceChanged();
    }
    clearDesiredTracks();
    clearPlaybackState();
}

void VideoSurface::setPlexHeaders(const QString &token) {
    if (!m_mpv || !m_mpvInitialized || token.isEmpty()) return;
    QByteArray headers = QByteArrayLiteral("X-Plex-Token: ") + token.toUtf8()
        + QByteArrayLiteral("\r\nX-Plex-Client-Identifier: faun-desktop")
        + QByteArrayLiteral("\r\nX-Plex-Client-Profile-Name: generic");
    mpv_set_option_string(m_mpv, "http-header-fields", headers.constData());
}

void VideoSurface::mpvSeek(qint64 ms) {
    if (m_mpv) {
        double sec = static_cast<double>(ms) / 1000.0;
        char buf[64];
        snprintf(buf, sizeof(buf), "%.3f", sec);
        const char *args[] = {"seek", buf, "absolute", nullptr};
        mpv_command_async(m_mpv, 0, args);
    }
}

void VideoSurface::mpvSetVolume(int vol) {
    if (m_mpv) {
        double v = static_cast<double>(qBound(0, vol, 100));
        mpv_set_property_async(m_mpv, 0, "volume", MPV_FORMAT_DOUBLE, &v);
    }
}

void VideoSurface::mpvSkipBack(qint64 ms) {
    if (m_mpv) {
        mpvSeek(m_position - ms);
    }
}

void VideoSurface::mpvSkipForward(qint64 ms) {
    if (m_mpv) {
        qint64 target = m_position + ms;
        if (m_duration > 0 && target > m_duration) target = m_duration;
        mpvSeek(target);
    }
}

void VideoSurface::mpvSelectAudioTrack(const QString &trackId) {
    qCDebug(faunPlaybackLog) << "mpv audio track selection requested"
             << "trackId" << trackId
             << "currentAid" << m_currentAudioId
             << "source" << sanitizedUrl(m_source);
    if (!m_mpv || trackId.isEmpty() || m_source.isEmpty()) {
        qCWarning(faunPlaybackLog) << "mpv audio track selection ignored"
                 << "missingMpv" << !m_mpv
                 << "missingTrackId" << trackId.isEmpty()
                 << "missingSource" << m_source.isEmpty();
        return;
    }
    const QByteArray utf8 = trackId.toUtf8();
    m_desiredAudioId = trackId;
    mpv_set_property_string(m_mpv, "aid", utf8.constData());
}

void VideoSurface::mpvSelectSubtitleTrack(const QString &trackId) {
    qCDebug(faunPlaybackLog) << "mpv subtitle track selection requested"
             << "trackId" << trackId
             << "currentSid" << m_currentSubtitleId
             << "source" << sanitizedUrl(m_source);
    if (!m_mpv || m_source.isEmpty()) {
        qCWarning(faunPlaybackLog) << "mpv subtitle track selection ignored"
                 << "missingMpv" << !m_mpv
                 << "missingSource" << m_source.isEmpty();
        return;
    }
    const QString normalized = normalizedSubtitleTrackId(trackId);
    const QByteArray utf8 = normalized.toUtf8();
    m_desiredSubtitleId = normalized;
    mpv_set_property_string(m_mpv, "sid", utf8.constData());
}

void VideoSurface::mpvSetInitialTracks(const QString &audioTrackId, const QString &subtitleTrackId) {
    qCDebug(faunPlaybackLog) << "mpv initial track selection requested"
             << "audioTrackId" << audioTrackId
             << "subtitleTrackId" << subtitleTrackId
             << "source" << sanitizedUrl(m_source);
    if (!m_mpv)
        return;
    m_desiredAudioId = audioTrackId;
    m_desiredSubtitleId = subtitleTrackId.isEmpty() ? QString() : normalizedSubtitleTrackId(subtitleTrackId);
}

void VideoSurface::mpvSelectChapter(int chapterIndex) {
    if (!m_mpv)
        return;
    int64_t value = chapterIndex;
    mpv_set_property_async(m_mpv, 0, "chapter", MPV_FORMAT_INT64, &value);
}

void VideoSurface::mpvChapterPrevious() {
    if (!m_mpv)
        return;
    const char *args[] = {"add", "chapter", "-1", nullptr};
    mpv_command_async(m_mpv, 0, args);
}

void VideoSurface::mpvChapterNext() {
    if (!m_mpv)
        return;
    const char *args[] = {"add", "chapter", "1", nullptr};
    mpv_command_async(m_mpv, 0, args);
}

void VideoSurface::mpvSetSpeed(double speed) {
    if (!m_mpv)
        return;
    double clamped = qBound(0.25, speed, 4.0);
    mpv_set_property_async(m_mpv, 0, "speed", MPV_FORMAT_DOUBLE, &clamped);
}

void VideoSurface::mpvSetSubtitleColor(const QString &color) {
    if (!m_mpv || color.isEmpty())
        return;
    const QByteArray utf8 = color.toUtf8();
    mpv_set_property_string(m_mpv, "sub-color", utf8.constData());
}

void VideoSurface::mpvSetSubtitlePosition(int position) {
    if (!m_mpv)
        return;
    int64_t value = qBound(0, position, 100);
    mpv_set_property_async(m_mpv, 0, "sub-pos", MPV_FORMAT_INT64, &value);
}

void VideoSurface::mpvSetSubtitleScale(double scale) {
    if (!m_mpv)
        return;
    double clamped = qBound(0.1, scale, 10.0);
    mpv_set_property_async(m_mpv, 0, "sub-scale", MPV_FORMAT_DOUBLE, &clamped);
}

void VideoSurface::clearPlaybackState() {
    if (m_duration != 0) {
        m_duration = 0;
        emit durationChanged();
    }
    if (m_position != 0) {
        m_position = 0;
        emit positionChanged();
    }
    if (m_playing) {
        m_playing = false;
        emit playingChanged();
    }
    setLoading(false);
    setErrorText({});
    if (m_audioTracksJson != "[]") {
        m_audioTracksJson = "[]";
        emit audioTracksJsonChanged();
    }
    if (m_subtitleTracksJson != "[]") {
        m_subtitleTracksJson = "[]";
        emit subtitleTracksJsonChanged();
    }
    if (m_chaptersJson != "[]") {
        m_chaptersJson = "[]";
        emit chaptersJsonChanged();
    }
    if (m_currentAudioId != "auto") {
        m_currentAudioId = "auto";
        emit currentAudioIdChanged();
    }
    if (m_currentSubtitleId != "no") {
        m_currentSubtitleId = "no";
        emit currentSubtitleIdChanged();
    }
    if (!qFuzzyCompare(m_speed, 1.0)) {
        m_speed = 1.0;
        emit speedChanged();
    }
    if (m_subtitleColor != "#FFFFFF") {
        m_subtitleColor = "#FFFFFF";
        emit subtitleColorChanged();
    }
    if (m_subtitlePosition != 100) {
        m_subtitlePosition = 100;
        emit subtitlePositionChanged();
    }
    if (!qFuzzyCompare(m_subtitleScale, 1.0)) {
        m_subtitleScale = 1.0;
        emit subtitleScaleChanged();
    }
}

void VideoSurface::clearFileMetadata() {
    if (m_duration != 0) {
        m_duration = 0;
        emit durationChanged();
    }
    if (m_position != 0) {
        m_position = 0;
        emit positionChanged();
    }
    if (m_audioTracksJson != "[]") {
        m_audioTracksJson = "[]";
        emit audioTracksJsonChanged();
    }
    if (m_subtitleTracksJson != "[]") {
        m_subtitleTracksJson = "[]";
        emit subtitleTracksJsonChanged();
    }
    if (m_chaptersJson != "[]") {
        m_chaptersJson = "[]";
        emit chaptersJsonChanged();
    }
    if (m_currentAudioId != "auto") {
        m_currentAudioId = "auto";
        emit currentAudioIdChanged();
    }
    if (m_currentSubtitleId != "no") {
        m_currentSubtitleId = "no";
        emit currentSubtitleIdChanged();
    }
}

void VideoSurface::clearDesiredTracks() {
    m_desiredAudioId.clear();
    m_desiredSubtitleId.clear();
}

QString VideoSurface::loadFileOptions() const {
    QStringList options;
    if (!m_desiredAudioId.isEmpty())
        options.append(QStringLiteral("aid=%1").arg(m_desiredAudioId));
    if (!m_desiredSubtitleId.isEmpty())
        options.append(QStringLiteral("sid=%1").arg(m_desiredSubtitleId));
    const QString joined = options.join(',');
    if (!joined.isEmpty())
        qCInfo(faunPlaybackLog) << "mpv loadfile per-file options" << joined;
    return joined;
}

QString VideoSurface::normalizedSubtitleTrackId(const QString &trackId) {
    return (trackId.isEmpty() || trackId == QStringLiteral("0")) ? QStringLiteral("no") : trackId;
}

void VideoSurface::applyDesiredAudioTrack(const QString &reportedTrackId) {
    if (!m_mpv || m_source.isEmpty() || m_desiredAudioId.isEmpty() || reportedTrackId == m_desiredAudioId)
        return;

    qCWarning(faunPlaybackLog) << "mpv reapplying desired audio track"
             << "reportedAid" << reportedTrackId
             << "desiredAid" << m_desiredAudioId
             << "source" << sanitizedUrl(m_source);
    const QByteArray utf8 = m_desiredAudioId.toUtf8();
    mpv_set_property_string(m_mpv, "aid", utf8.constData());
}

void VideoSurface::applyDesiredSubtitleTrack(const QString &reportedTrackId) {
    if (!m_mpv || m_source.isEmpty() || m_desiredSubtitleId.isEmpty() || reportedTrackId == m_desiredSubtitleId)
        return;

    qCWarning(faunPlaybackLog) << "mpv reapplying desired subtitle track"
             << "reportedSid" << reportedTrackId
             << "desiredSid" << m_desiredSubtitleId
             << "source" << sanitizedUrl(m_source);
    const QByteArray utf8 = m_desiredSubtitleId.toUtf8();
    mpv_set_property_string(m_mpv, "sid", utf8.constData());
}

void VideoSurface::setLoading(bool loading) {
    if (m_loading == loading)
        return;
    m_loading = loading;
    emit loadingChanged();
}

void VideoSurface::setErrorText(const QString &errorText) {
    if (m_errorText == errorText)
        return;
    m_errorText = errorText;
    emit errorTextChanged();
}

void VideoSurface::updateTrackList(const mpv_node *node) {
    const QJsonArray tracks = mpvNodeToJson(node).toArray();
    QJsonArray audioTracks;
    QJsonArray subtitleTracks;

    for (const auto &value : tracks) {
        QJsonObject track = value.toObject();
        const QString type = track["type"].toString();
        QJsonObject item;
        const QJsonValue id = track["id"];
        item["id"] = id.isDouble() ? QString::number(id.toInt()) : id.toString();
        item["title"] = track["title"].toString();
        item["lang"] = track["lang"].toString();
        item["codec"] = track["codec"].toString();
        item["default"] = track["default"].toBool();
        item["forced"] = track["forced"].toBool();
        item["external"] = track["external"].toBool();
        item["selected"] = track["selected"].toBool();

        if (type == "audio")
            audioTracks.append(item);
        else if (type == "sub")
            subtitleTracks.append(item);
    }

    qCDebug(faunPlaybackLog) << "mpv track list updated"
             << "audioTracks" << QString::fromUtf8(QJsonDocument(audioTracks).toJson(QJsonDocument::Compact))
             << "subtitleTracks" << QString::fromUtf8(QJsonDocument(subtitleTracks).toJson(QJsonDocument::Compact));

    const QString audioJson = jsonCompact(audioTracks);
    if (m_audioTracksJson != audioJson) {
        m_audioTracksJson = audioJson;
        emit audioTracksJsonChanged();
    }

    const QString subtitleJson = jsonCompact(subtitleTracks);
    if (m_subtitleTracksJson != subtitleJson) {
        m_subtitleTracksJson = subtitleJson;
        emit subtitleTracksJsonChanged();
    }
}

void VideoSurface::updateChapterList(const mpv_node *node) {
    const QJsonArray chapters = mpvNodeToJson(node).toArray();
    QJsonArray normalized;
    for (int i = 0; i < chapters.size(); ++i) {
        const QJsonObject chapter = chapters.at(i).toObject();
        QJsonObject item;
        item["index"] = i;
        item["title"] = chapter["title"].toString(QStringLiteral("Chapter %1").arg(i + 1));
        item["time"] = chapter["time"];
        normalized.append(item);
    }

    const QString json = jsonCompact(normalized);
    if (m_chaptersJson != json) {
        m_chaptersJson = json;
        emit chaptersJsonChanged();
    }
}

void VideoSurface::onMpvEvents() {
    if (!m_mpv) return;
    while (true) {
        mpv_event *event = mpv_wait_event(m_mpv, 0);
        if (event->event_id == MPV_EVENT_NONE) break;

        switch (event->event_id) {
        case MPV_EVENT_START_FILE:
            setLoading(true);
            setErrorText({});
            break;
        case MPV_EVENT_FILE_LOADED:
            setLoading(false);
            break;
        case MPV_EVENT_PROPERTY_CHANGE: {
            auto *prop = static_cast<mpv_event_property *>(event->data);
            if (prop->name && prop->format == MPV_FORMAT_DOUBLE) {
                double val = *static_cast<double *>(prop->data);
                if (strcmp(prop->name, "duration") == 0) {
                    m_duration = static_cast<qint64>(val * 1000.0);
                    emit durationChanged();
                } else if (strcmp(prop->name, "time-pos") == 0) {
                    m_position = static_cast<qint64>(val * 1000.0);
                    emit positionChanged();
                } else if (strcmp(prop->name, "volume") == 0) {
                    int v = static_cast<int>(val);
                    if (m_volume != v) { m_volume = v; emit volumeChanged(); }
                } else if (strcmp(prop->name, "speed") == 0) {
                    if (!qFuzzyCompare(m_speed, val)) {
                        m_speed = val;
                        emit speedChanged();
                    }
                } else if (strcmp(prop->name, "sub-scale") == 0) {
                    if (!qFuzzyCompare(m_subtitleScale, val)) {
                        m_subtitleScale = val;
                        emit subtitleScaleChanged();
                    }
                }
            } else if (prop->name && prop->format == MPV_FORMAT_FLAG) {
                if (strcmp(prop->name, "pause") == 0) {
                    int paused = *static_cast<int *>(prop->data);
                    bool newPlaying = !paused;
                    if (m_playing != newPlaying) {
                        m_playing = newPlaying;
                        emit playingChanged();
                    }
                } else if (strcmp(prop->name, "paused-for-cache") == 0 || strcmp(prop->name, "core-idle") == 0) {
                    int active = *static_cast<int *>(prop->data);
                    setLoading(active != 0 && !m_source.isEmpty());
                }
            } else if (prop->name && prop->format == MPV_FORMAT_INT64) {
                if (strcmp(prop->name, "sub-pos") == 0) {
                    int value = static_cast<int>(*static_cast<int64_t *>(prop->data));
                    if (m_subtitlePosition != value) {
                        m_subtitlePosition = value;
                        emit subtitlePositionChanged();
                    }
                }
            } else if (prop->name && prop->format == MPV_FORMAT_STRING) {
                const char *rawValue = prop->data ? *static_cast<char **>(prop->data) : "";
                const QString value = QString::fromUtf8(rawValue ? rawValue : "");
                if (strcmp(prop->name, "aid") == 0 && m_currentAudioId != value) {
                    qCDebug(faunPlaybackLog) << "mpv aid changed"
                             << "from" << m_currentAudioId
                             << "to" << value;
                    m_currentAudioId = value;
                    emit currentAudioIdChanged();
                    applyDesiredAudioTrack(value);
                } else if (strcmp(prop->name, "sid") == 0 && m_currentSubtitleId != value) {
                    qCDebug(faunPlaybackLog) << "mpv sid changed"
                             << "from" << m_currentSubtitleId
                             << "to" << value;
                    m_currentSubtitleId = value;
                    emit currentSubtitleIdChanged();
                    applyDesiredSubtitleTrack(value);
                } else if (strcmp(prop->name, "sub-color") == 0 && m_subtitleColor != value) {
                    m_subtitleColor = value;
                    emit subtitleColorChanged();
                }
            } else if (prop->name && prop->format == MPV_FORMAT_NODE) {
                const auto *node = static_cast<mpv_node *>(prop->data);
                if (strcmp(prop->name, "track-list") == 0)
                    updateTrackList(node);
                else if (strcmp(prop->name, "chapter-list") == 0)
                    updateChapterList(node);
            }
            break;
        }
        case MPV_EVENT_END_FILE: {
            auto *ef = static_cast<mpv_event_end_file *>(event->data);
            bool ended = (ef->reason == MPV_END_FILE_REASON_EOF);
            qWarning().noquote() << "MPV_EVENT_END_FILE source" << m_source.toString()
                                 << "reason" << ef->reason
                                 << "error" << ef->error
                                 << "errorText" << mpvErrorString(ef->error);
            setLoading(false);
            if (ef->reason == MPV_END_FILE_REASON_ERROR)
                setErrorText(mpvErrorString(ef->error));
            if (ended) {
                m_playing = false;
                emit playingChanged();
                emit playbackEnded();
            }
            break;
        }
        case MPV_EVENT_LOG_MESSAGE: {
            auto *msg = static_cast<mpv_event_log_message *>(event->data);
            qWarning("MPV_LOG prefix=%s level=%s text=%s", msg->prefix, msg->level, msg->text);
            break;
        }
        default:
            break;
        }
    }
}

QQuickFramebufferObject::Renderer *VideoSurface::createRenderer() const {
    return new VideoSurfaceRenderer(const_cast<VideoSurface *>(this));
}

VideoSurfaceRenderer::VideoSurfaceRenderer(VideoSurface *surface)
    : m_surface(surface)
{
}

QOpenGLFramebufferObject *VideoSurfaceRenderer::createFramebufferObject(const QSize &size) {
    m_fboSize = size;
    QOpenGLFramebufferObjectFormat format;
    format.setAttachment(QOpenGLFramebufferObject::CombinedDepthStencil);
    format.setSamples(0);
    return new QOpenGLFramebufferObject(size, format);
}

void VideoSurfaceRenderer::synchronize(QQuickFramebufferObject *) {
    // Property reading happens via mpv events on main thread (onMpvEvents)
}

void VideoSurfaceRenderer::render() {
    if (!m_surface || !m_surface->m_mpv) return;

    QOpenGLContext *glCtx = QOpenGLContext::currentContext();
    if (!glCtx) return;

    if (!m_surface->m_mpvRenderCtx) {
        mpv_opengl_init_params glParams = {
            .get_proc_address = [](void *ctx, const char *name) -> void * {
                auto *context = static_cast<QOpenGLContext *>(ctx);
                return reinterpret_cast<void *>(context->getProcAddress(name));
            },
            .get_proc_address_ctx = glCtx,
        };

        mpv_render_param params[] = {
            {MPV_RENDER_PARAM_API_TYPE, const_cast<char *>(MPV_RENDER_API_TYPE_OPENGL)},
            {MPV_RENDER_PARAM_OPENGL_INIT_PARAMS, &glParams},
            {MPV_RENDER_PARAM_INVALID, nullptr},
        };

        if (mpv_render_context_create(&m_surface->m_mpvRenderCtx, m_surface->m_mpv, params) >= 0) {
            mpv_render_context_set_update_callback(m_surface->m_mpvRenderCtx, onRenderUpdate, m_surface);
        }
    }

    if (m_surface->m_mpvRenderCtx) {
        int w = m_fboSize.width();
        int h = m_fboSize.height();

        mpv_opengl_fbo mpvFbo = {
            .fbo = static_cast<int>(framebufferObject()->handle()),
            .w = w,
            .h = h,
        };

        int flipY = 0;
        mpv_render_param renderParams[] = {
            {MPV_RENDER_PARAM_OPENGL_FBO, &mpvFbo},
            {MPV_RENDER_PARAM_INVALID, nullptr},
        };

        mpv_render_context_render(m_surface->m_mpvRenderCtx, renderParams);
    }

    framebufferObject()->release();
    QQuickFramebufferObject::Renderer::update();
}

void register_video_surface() {
    qmlRegisterType<VideoSurface>("com.faun.native", 1, 0, "VideoSurface");
}
