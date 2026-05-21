#include "Logging.h"

Q_LOGGING_CATEGORY(faunPlaybackLog, "faun.playback")

QString normalizeFaunLogLevel(const QString &level) {
    const QString normalized = level.trimmed().toLower();
    if (normalized == QStringLiteral("debug") || normalized == QStringLiteral("info") || normalized == QStringLiteral("error"))
        return normalized;
    return QStringLiteral("info");
}

void applyFaunLogLevel(const QString &level) {
    const QString normalized = normalizeFaunLogLevel(level);
    const bool debug = normalized == QStringLiteral("debug");
    const bool info = normalized == QStringLiteral("info") || debug;
    const bool error = normalized == QStringLiteral("error") || info || debug;
    QLoggingCategory::setFilterRules(QStringLiteral(
        "faun.playback.debug=%1\n"
        "faun.playback.info=%2\n"
        "faun.playback.warning=%3\n"
        "faun.playback.critical=%3"
    ).arg(debug ? QStringLiteral("true") : QStringLiteral("false"),
          info ? QStringLiteral("true") : QStringLiteral("false"),
          error ? QStringLiteral("true") : QStringLiteral("false")));
}
