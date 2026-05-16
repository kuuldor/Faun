#include "VideoSurface.h"

#include <QtOpenGL/QOpenGLFramebufferObject>
#include <QtGui/QOpenGLContext>

#include <mpv/client.h>
#include <mpv/render.h>
#include <mpv/render_gl.h>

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

    mpv_observe_property(m_mpv, 0, "duration", MPV_FORMAT_DOUBLE);
    mpv_observe_property(m_mpv, 0, "time-pos", MPV_FORMAT_DOUBLE);
    mpv_observe_property(m_mpv, 0, "pause", MPV_FORMAT_FLAG);
    mpv_observe_property(m_mpv, 0, "volume", MPV_FORMAT_DOUBLE);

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
    if (m_source == url) return;
    m_source = url;
    emit sourceChanged();

    if (!m_mpv) return;

    if (!url.isValid() || url.isEmpty()) {
        const char *args[] = {"stop", nullptr};
        mpv_command_async(m_mpv, 0, args);
        clearPlaybackState();
        return;
    }

    const QByteArray utf8 = url.toString().toUtf8();
    const char *args[] = {"loadfile", utf8.constData(), "replace", nullptr};
    mpv_command_async(m_mpv, 0, args);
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
    const char *args[] = {"loadfile", utf8.constData(), "replace", nullptr};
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
    clearPlaybackState();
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
}

void VideoSurface::onMpvEvents() {
    if (!m_mpv) return;
    while (true) {
        mpv_event *event = mpv_wait_event(m_mpv, 0);
        if (event->event_id == MPV_EVENT_NONE) break;

        switch (event->event_id) {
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
                }
            } else if (prop->name && prop->format == MPV_FORMAT_FLAG) {
                if (strcmp(prop->name, "pause") == 0) {
                    int paused = *static_cast<int *>(prop->data);
                    bool newPlaying = !paused;
                    if (m_playing != newPlaying) {
                        m_playing = newPlaying;
                        emit playingChanged();
                    }
                }
            }
            break;
        }
        case MPV_EVENT_END_FILE: {
            auto *ef = static_cast<mpv_event_end_file *>(event->data);
            bool ended = (ef->reason == MPV_END_FILE_REASON_EOF);
            if (ended) {
                m_playing = false;
                emit playingChanged();
                emit playbackEnded();
            }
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
