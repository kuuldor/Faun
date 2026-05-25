#include <QGuiApplication>
#include <QDir>
#include <clocale>
#include <QNetworkAccessManager>
#include <QNetworkDiskCache>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QQmlApplicationEngine>
#include <QQmlNetworkAccessManagerFactory>
#include <QQuickWindow>
#include <QtQuickControls2/QQuickStyle>
#include <QSettings>
#include <QSslError>
#include <QStandardPaths>

#include "AppContext.h"
#include "Logging.h"
#include "VideoSurface.h"

class CachedNetworkAccessManager : public QNetworkAccessManager {
public:
    explicit CachedNetworkAccessManager(QObject *parent = nullptr)
        : QNetworkAccessManager(parent) {}

protected:
    QNetworkReply *createRequest(Operation op, const QNetworkRequest &request, QIODevice *outgoingData = nullptr) override {
        QNetworkRequest cachedRequest(request);
        const auto url = cachedRequest.url();
        const bool isArtworkRequest = url.path().contains("/photo/:/transcode");

        if (op == GetOperation && isArtworkRequest) {
            cachedRequest.setAttribute(QNetworkRequest::CacheLoadControlAttribute, QNetworkRequest::PreferCache);
            cachedRequest.setAttribute(QNetworkRequest::CacheSaveControlAttribute, true);
        }

        return QNetworkAccessManager::createRequest(op, cachedRequest, outgoingData);
    }
};

class QmlNetworkAccessManagerFactory : public QQmlNetworkAccessManagerFactory {
public:
    QNetworkAccessManager *create(QObject *parent) override {
        auto *manager = new CachedNetworkAccessManager(parent);

        auto *cache = new QNetworkDiskCache(manager);
        QString cacheDir = QStandardPaths::writableLocation(QStandardPaths::CacheLocation);
        if (cacheDir.isEmpty())
            cacheDir = QDir::tempPath() + "/Faun";
        cacheDir += "/qml-network-cache";
        QDir().mkpath(cacheDir);

        cache->setCacheDirectory(cacheDir);
        cache->setMaximumCacheSize(512 * 1024 * 1024);
        manager->setCache(cache);
        QObject::connect(manager, &QNetworkAccessManager::sslErrors, manager, [](QNetworkReply *reply, const QList<QSslError> &errors) {
            QSettings settings;
            if (settings.value("auth/manualServerUrl", false).toBool()
                    && !settings.value("auth/verifyServerCertificate", true).toBool()) {
                const QString serverHost = QUrl(settings.value("auth/serverUrl").toString()).host();
                if (!serverHost.isEmpty() && reply->url().host() == serverHost)
                    reply->ignoreSslErrors(errors);
            }
        });

        return manager;
    }
};

int main(int argc, char *argv[]) {
    qputenv("LC_NUMERIC", "C");
    setlocale(LC_NUMERIC, "C");

    QQuickStyle::setStyle(QStringLiteral("Fusion"));
    QQuickWindow::setGraphicsApi(QSGRendererInterface::OpenGL);

    QGuiApplication app(argc, argv);
    applyFaunLogLevel(QSettings().value("diagnostics/logLevel", "info").toString());

    QmlNetworkAccessManagerFactory networkFactory;
    QQmlApplicationEngine engine;
    engine.setNetworkAccessManagerFactory(&networkFactory);

    register_video_surface();

    engine.load(QUrl("qrc:/com/faun/app/qml/Main.qml"));

    if (engine.rootObjects().isEmpty())
        return -1;

    return app.exec();
}
