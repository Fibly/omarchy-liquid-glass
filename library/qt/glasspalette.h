#pragma once
#include <QColor>
#include <QDir>
#include <QFile>
#include <QFileSystemWatcher>
#include <QJsonDocument>
#include <QJsonObject>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQmlPropertyMap>
#include <QTimer>
#include <functional>

// Share Omarchy's local wallpaper palette with this window. Watch the small
// published result, so no app has to sample or decode the wallpaper again.
// Native clients can fold the same validated colors into their own theme.
// The first available palette is delivered synchronously, then on changes.
inline void watchGlassPalette(QObject &owner, std::function<void(const QVariantMap &)> publish) {
    const auto runtime = qEnvironmentVariable("XDG_RUNTIME_DIR");
    if (runtime.isEmpty() || !QDir::isAbsolutePath(runtime)) return;
    const auto path = runtime + QStringLiteral("/omarchy-glass-active.json");
    auto *watch = new QFileSystemWatcher(&owner);
    auto *settle = new QTimer(&owner);
    settle->setSingleShot(true);
    settle->setInterval(48);
    const auto read = [publish,watch,runtime,path] {
        // Atomic replacement changes the inode. Rearm before reading, and
        // listen on the directory only while the published file is missing.
        if (!watch->files().contains(path)) watch->addPath(path);
        if (!watch->files().contains(path)) {
            if (!watch->directories().contains(runtime)) watch->addPath(runtime);
            if (!watch->addPath(path)) {
                publish({});
                return;
            }
        }
        if (watch->directories().contains(runtime)) watch->removePath(runtime);
        QFile file(path);
        if (!file.open(QIODevice::ReadOnly) || file.size() > 16384) return;
        const auto obj = QJsonDocument::fromJson(file.read(16384)).object();
        QVariantMap colors;
        for (const auto &key : {QStringLiteral("base"),QStringLiteral("deep"),
                                QStringLiteral("rim"),QStringLiteral("glow"),
                                QStringLiteral("flash"),QStringLiteral("accent"),
                                QStringLiteral("reflection")}) {
            const auto value = obj.value(key).toString();
            if (value.size()!=7 || !value.startsWith(QLatin1Char('#'))) return;
            const QColor color(value);
            if (!color.isValid()) return;
            colors.insert(key,color);
        }
        publish(colors);
    };
    QObject::connect(watch, &QFileSystemWatcher::fileChanged, settle, [settle]{ settle->start(); });
    QObject::connect(watch, &QFileSystemWatcher::directoryChanged, settle, [settle,path]{
        if (QFile::exists(path) && !settle->isActive()) settle->start();
    });
    QObject::connect(settle, &QTimer::timeout, &owner, read);
    read();
}

inline void installGlassPalette(QQmlEngine &engine) {
#if QT_VERSION >= QT_VERSION_CHECK(6, 11, 0)
    auto *palette = QQmlPropertyMap::create(&engine);
#else
    auto *palette = new QQmlPropertyMap(&engine);
#endif
    palette->insert(QStringLiteral("tones"), QVariantMap{});
    engine.rootContext()->setContextProperty(QStringLiteral("desktopGlass"), palette);
    watchGlassPalette(*palette, [palette](const QVariantMap &colors) {
        if (palette->value(QStringLiteral("tones")).toMap() != colors)
            palette->insert(QStringLiteral("tones"), colors);
    });
}
