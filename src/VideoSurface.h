#pragma once

#include <QtQuick/QQuickFramebufferObject>
#include <QUrl>

struct mpv_handle;
struct mpv_render_context;

class VideoSurface : public QQuickFramebufferObject {
    Q_OBJECT
    Q_PROPERTY(QUrl source READ source WRITE setSource NOTIFY sourceChanged)
    Q_PROPERTY(qint64 duration READ duration NOTIFY durationChanged)
    Q_PROPERTY(qint64 position READ position NOTIFY positionChanged)
    Q_PROPERTY(bool playing READ playing NOTIFY playingChanged)
    Q_PROPERTY(int volume READ volume NOTIFY volumeChanged)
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

    Q_INVOKABLE void mpvPlay();
    Q_INVOKABLE void mpvPause();
    Q_INVOKABLE void mpvReplay();
    Q_INVOKABLE void mpvStop();
    Q_INVOKABLE void mpvSeek(qint64 ms);
    Q_INVOKABLE void mpvSetVolume(int vol);
    Q_INVOKABLE void mpvSkipBack(qint64 ms);
    Q_INVOKABLE void mpvSkipForward(qint64 ms);

    Renderer *createRenderer() const override;

    mpv_handle *mpv() const { return m_mpv; }
    mpv_render_context *mpvRenderContext() const { return m_mpvRenderCtx; }

signals:
    void sourceChanged();
    void durationChanged();
    void positionChanged();
    void playingChanged();
    void volumeChanged();
    void playbackEnded();

private:
    friend class VideoSurfaceRenderer;
    Q_INVOKABLE void onMpvEvents();
    void clearPlaybackState();

    QUrl m_source;
    qint64 m_duration = 0;
    qint64 m_position = 0;
    bool m_playing = false;
    int m_volume = 100;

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
