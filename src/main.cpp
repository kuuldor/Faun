#include <QGuiApplication>
#include <QQmlApplicationEngine>

#include "AppContext.h"
#include "VideoSurface.h"

int main(int argc, char *argv[]) {
    QGuiApplication app(argc, argv);
    QQmlApplicationEngine engine;

    register_video_surface();

    engine.load(QUrl("qrc:/com/faun/app/qml/Main.qml"));

    if (engine.rootObjects().isEmpty())
        return -1;

    return app.exec();
}
