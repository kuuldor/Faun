#pragma once

#include <QtQuick/QQuickFramebufferObject>

class VideoSurface : public QQuickFramebufferObject {
    Q_OBJECT
public:
    explicit VideoSurface(QQuickItem* parent = nullptr);
    Renderer* createRenderer() const override;
};

void register_video_surface();
