#pragma once

#include <QLoggingCategory>
#include <QString>

Q_DECLARE_LOGGING_CATEGORY(faunPlaybackLog)

QString normalizeFaunLogLevel(const QString &level);
void applyFaunLogLevel(const QString &level);
