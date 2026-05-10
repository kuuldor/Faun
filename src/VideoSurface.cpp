#include "VideoSurface.h"

#include <QtOpenGL/QOpenGLFramebufferObject>
#include <QtQml/qqml.h>

class VideoSurfaceRenderer : public QQuickFramebufferObject::Renderer {
public:
    QOpenGLFramebufferObject* createFramebufferObject(const QSize& size) override {
        QOpenGLFramebufferObjectFormat format;
        format.setAttachment(QOpenGLFramebufferObject::CombinedDepthStencil);
        return new QOpenGLFramebufferObject(size, format);
    }

    void render() override {
    }
};

VideoSurface::VideoSurface(QQuickItem* parent)
    : QQuickFramebufferObject(parent) {
    setMirrorVertically(true);
}

QQuickFramebufferObject::Renderer* VideoSurface::createRenderer() const {
    return new VideoSurfaceRenderer();
}

void register_video_surface() {
    qmlRegisterType<VideoSurface>("com.faun.native", 1, 0, "VideoSurface");
}
