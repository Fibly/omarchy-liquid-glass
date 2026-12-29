#include "../qt/glasspalette.h"
#include <QGuiApplication>
#include <QQmlComponent>
#include <QSaveFile>
#include <QScopedPointer>
#include <QTemporaryDir>
#include <QTest>
#include <cstdio>

// Load the actual QML kit and drive it with the two palettes sampled by Python.
// The test writes only to a temporary runtime directory.
int main(int argc, char **argv) {
    QTemporaryDir session;
    if (!session.isValid() || argc != 4) return 1;
    qputenv("XDG_RUNTIME_DIR", session.path().toUtf8());
    QGuiApplication app(argc, argv);
    QQmlApplicationEngine engine;
    installGlassPalette(engine);
    QQmlComponent view(&engine);
    view.setData(R"(
        import QtQuick
        import "../qml" as FG
        FG.GlassPanel {
            tones: desktopGlass.tones
            FG.GlassButton { objectName: "action"; text: "Apply"; accent: parent.accent }
        }
    )", QUrl::fromLocalFile(QDir(QString::fromLocal8Bit(argv[1])).filePath("Sample.qml")));
    QScopedPointer<QObject> panel(view.create());
    if (!panel) {
        qCritical().noquote() << view.errorString();
        return 2;
    }
    auto *action = panel->findChild<QObject *>("action");
    if (!action) return 3;
    const QStringList keys{"base", "deep", "rim", "glow", "flash", "accent", "reflection"};
    const auto current = [&] {
        QJsonObject colors;
        for (const auto &key : keys)
            colors[key] = panel->property(key.toUtf8().constData()).value<QColor>().name();
        return colors;
    };
    const auto fallback = current();
    const auto filename = session.filePath("omarchy-glass-active.json");
    const auto publish = [&](const QByteArray &contents) {
        QSaveFile file(filename);
        if (!file.open(QIODevice::WriteOnly) || file.write(contents) != contents.size() || !file.commit())
            qFatal("Unable to save the test palette");
    };
    const auto matches = [&](const QJsonObject &palette) {
        const auto live = current();
        for (const auto &key : keys)
            if (live[key] != palette[key]) return false;
        return action->property("accent").value<QColor>().name() == palette["accent"].toString();
    };
    const auto awaitColors = [&](const QJsonObject &palette) {
        if (!QTest::qWaitFor([&] { return matches(palette); }, 2000))
            qFatal("Expected %s, received %s", QJsonDocument(palette).toJson().constData(),
                   QJsonDocument(current()).toJson().constData());
    };
    const auto first = QJsonDocument::fromJson(argv[2]).object();
    const auto second = QJsonDocument::fromJson(argv[3]).object();
    if (first["accent"] == second["accent"] || !panel->property("tones").toMap().isEmpty()) return 4;
    awaitColors(fallback);
    publish(argv[2]);
    awaitColors(first);
    publish(argv[3]);
    awaitColors(second);
    auto broken = first;
    broken["rim"] = "#12zz00";
    publish(QJsonDocument(broken).toJson());
    QTest::qWait(150);
    if (!matches(second)) return 5;
    publish(QByteArray(20000, 'x'));
    QTest::qWait(150);
    if (!matches(second)) return 6;
    if (!QFile::remove(filename)) return 7;
    awaitColors(fallback);
    for (int i = 0; i < 32; ++i) publish(i % 2 ? argv[3] : argv[2]);
    awaitColors(second);
    publish(argv[2]);
    awaitColors(first);
    std::puts("PASS Qt palette bridge, seven color roles, fallback, rapid updates and recovery");
}
