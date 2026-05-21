#pragma once

#include <QtQuick/QQuickFramebufferObject>
#include <QUrl>
#include <QString>

struct mpv_handle;
struct mpv_render_context;

class VideoSurface : public QQuickFramebufferObject {
    Q_OBJECT
    Q_PROPERTY(QUrl source READ source WRITE setSource NOTIFY sourceChanged)
    Q_PROPERTY(qint64 duration READ duration NOTIFY durationChanged)
    Q_PROPERTY(qint64 position READ position NOTIFY positionChanged)
    Q_PROPERTY(bool playing READ playing NOTIFY playingChanged)
    Q_PROPERTY(int volume READ volume NOTIFY volumeChanged)
    Q_PROPERTY(QString audioTracksJson READ audioTracksJson NOTIFY audioTracksJsonChanged)
    Q_PROPERTY(QString subtitleTracksJson READ subtitleTracksJson NOTIFY subtitleTracksJsonChanged)
    Q_PROPERTY(QString chaptersJson READ chaptersJson NOTIFY chaptersJsonChanged)
    Q_PROPERTY(QString currentAudioId READ currentAudioId NOTIFY currentAudioIdChanged)
    Q_PROPERTY(QString currentSubtitleId READ currentSubtitleId NOTIFY currentSubtitleIdChanged)
    Q_PROPERTY(double speed READ speed NOTIFY speedChanged)
    Q_PROPERTY(bool loading READ loading NOTIFY loadingChanged)
    Q_PROPERTY(QString errorText READ errorText NOTIFY errorTextChanged)
    Q_PROPERTY(QString subtitleColor READ subtitleColor NOTIFY subtitleColorChanged)
    Q_PROPERTY(int subtitlePosition READ subtitlePosition NOTIFY subtitlePositionChanged)
    Q_PROPERTY(double subtitleScale READ subtitleScale NOTIFY subtitleScaleChanged)
    QML_NAMED_ELEMENT(VideoSurface)

public:
    explicit VideoSurface(QQuickItem *parent = nullptr);
    ~VideoSurface() override;

    QUrl source() const { return m_source; }
    void setSource(const QUrl &url);

    qint64 duration() const { return m_duration; }
    qint64 position() const { return m_position; }
    bool playing() const { return m_playing; }
    int volume() const { return m_volume; }
    QString audioTracksJson() const { return m_audioTracksJson; }
    QString subtitleTracksJson() const { return m_subtitleTracksJson; }
    QString chaptersJson() const { return m_chaptersJson; }
    QString currentAudioId() const { return m_currentAudioId; }
    QString currentSubtitleId() const { return m_currentSubtitleId; }
    double speed() const { return m_speed; }
    bool loading() const { return m_loading; }
    QString errorText() const { return m_errorText; }
    QString subtitleColor() const { return m_subtitleColor; }
    int subtitlePosition() const { return m_subtitlePosition; }
    double subtitleScale() const { return m_subtitleScale; }

    Q_INVOKABLE void mpvPlay();
    Q_INVOKABLE void mpvPause();
    Q_INVOKABLE void mpvReplay();
    Q_INVOKABLE void mpvStop();
    Q_INVOKABLE void mpvSeek(qint64 ms);
    Q_INVOKABLE void mpvSetVolume(int vol);
    Q_INVOKABLE void mpvSkipBack(qint64 ms);
    Q_INVOKABLE void mpvSkipForward(qint64 ms);
    Q_INVOKABLE void mpvSelectAudioTrack(const QString &trackId);
    Q_INVOKABLE void mpvSelectSubtitleTrack(const QString &trackId);
    Q_INVOKABLE void mpvSetInitialTracks(const QString &audioTrackId, const QString &subtitleTrackId);
    Q_INVOKABLE void mpvSelectChapter(int chapterIndex);
    Q_INVOKABLE void mpvChapterPrevious();
    Q_INVOKABLE void mpvChapterNext();
    Q_INVOKABLE void mpvSetSpeed(double speed);
    Q_INVOKABLE void mpvSetSubtitleColor(const QString &color);
    Q_INVOKABLE void mpvSetSubtitlePosition(int position);
    Q_INVOKABLE void mpvSetSubtitleScale(double scale);
    Q_INVOKABLE void setPlexHeaders(const QString &token);

    Renderer *createRenderer() const override;

    mpv_handle *mpv() const { return m_mpv; }
    mpv_render_context *mpvRenderContext() const { return m_mpvRenderCtx; }

signals:
    void sourceChanged();
    void durationChanged();
    void positionChanged();
    void playingChanged();
    void volumeChanged();
    void audioTracksJsonChanged();
    void subtitleTracksJsonChanged();
    void chaptersJsonChanged();
    void currentAudioIdChanged();
    void currentSubtitleIdChanged();
    void speedChanged();
    void loadingChanged();
    void errorTextChanged();
    void subtitleColorChanged();
    void subtitlePositionChanged();
    void subtitleScaleChanged();
    void playbackEnded();

private:
    friend class VideoSurfaceRenderer;
    Q_INVOKABLE void onMpvEvents();
    void clearPlaybackState();
    void clearFileMetadata();
    void clearDesiredTracks();
    void applyDesiredAudioTrack(const QString &reportedTrackId);
    void applyDesiredSubtitleTrack(const QString &reportedTrackId);
    QString loadFileOptions() const;
    static QString normalizedSubtitleTrackId(const QString &trackId);
    void setLoading(bool loading);
    void setErrorText(const QString &errorText);
    void updateTrackList(const struct mpv_node *node);
    void updateChapterList(const struct mpv_node *node);

    QUrl m_source;
    qint64 m_duration = 0;
    qint64 m_position = 0;
    bool m_playing = false;
    int m_volume = 100;
    QString m_audioTracksJson{"[]"};
    QString m_subtitleTracksJson{"[]"};
    QString m_chaptersJson{"[]"};
    QString m_currentAudioId{"auto"};
    QString m_currentSubtitleId{"no"};
    QString m_desiredAudioId;
    QString m_desiredSubtitleId;
    double m_speed = 1.0;
    bool m_loading = false;
    QString m_errorText;
    QString m_subtitleColor{"#FFFFFF"};
    int m_subtitlePosition = 100;
    double m_subtitleScale = 1.0;

    mpv_handle *m_mpv = nullptr;
    mpv_render_context *m_mpvRenderCtx = nullptr;
    bool m_mpvInitialized = false;
};

void register_video_surface();

class VideoSurfaceRenderer : public QQuickFramebufferObject::Renderer {
public:
    explicit VideoSurfaceRenderer(VideoSurface *surface);
    QOpenGLFramebufferObject *createFramebufferObject(const QSize &size) override;
    void synchronize(QQuickFramebufferObject *item) override;
    void render() override;

private:
    VideoSurface *m_surface;
    QSize m_fboSize;
};
