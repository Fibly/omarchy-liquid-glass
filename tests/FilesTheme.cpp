// Compiled against the patched Folio core only by scripts/folio.py.
// No live compositor, existing runtime directory or wallpaper is needed.
#include "theme.h"
#include <QDir>
#include <QGuiApplication>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocalServer>
#include <QSaveFile>
#include <QTemporaryDir>
#include <QtTest>
#include <cmath>

class FilesTheme : public QObject {
    Q_OBJECT
    QTemporaryDir dir;

    static void write(const QString &path, const QByteArray &contents) {
        QSaveFile file(path);
        QVERIFY(file.open(QIODevice::WriteOnly));
        QCOMPARE(file.write(contents), contents.size());
        QVERIFY(file.commit());
    }

    QString runtime(const QString &name) const { return dir.filePath("runtime/" + name); }
    QString current() const { return dir.filePath("current"); }

    static double luminance(QColor color) {
        const auto lin = [](double c) { return c <= .04045 ? c / 12.92 : std::pow((c + .055) / 1.055, 2.4); };
        return .2126 * lin(color.redF()) + .7152 * lin(color.greenF()) + .0722 * lin(color.blueF());
    }

    static double contrast(QColor a, QColor b) {
        const auto x = luminance(a), y = luminance(b);
        return (std::max(x, y) + .05) / (std::min(x, y) + .05);
    }

private slots:
    void initTestCase() {
        QVERIFY(dir.isValid());
        QVERIFY(QDir().mkpath(dir.filePath("runtime")));
        QVERIFY(QDir().mkpath(dir.filePath("current/theme")));
        qputenv("XDG_RUNTIME_DIR", dir.filePath("runtime").toUtf8());
        qputenv("HOME", dir.path().toUtf8());
        qunsetenv("FIBLY_FILES_SOLID");
        qunsetenv("FIBLY_FILES_REDUCED_MOTION");
    }

    void paletteAndContrast() {
        write(current() + "/theme/colors.toml", "accent = \"#e0b0ff\"\nmode = \"light\"\n");
        const auto path = runtime("omarchy-glass-active.json");
        Theme theme(current(), nullptr, {}, {}, Theme::Appearance::Glass);
        const auto fallback = theme.glass();
        QVERIFY(!theme.light());
        QVERIFY(theme.solid() && theme.reducedMotion());
        QCOMPARE(theme.accent(), QColor("#e0b0ff"));
        QJsonObject live{{"base","#151820"}, {"deep","#0d1019"}, {"glow","#86a4cf"},
                         {"rim","#f1f3f8"}, {"accent","#a3debc"}, {"flash","#0fbe80"},
                         {"reflection","#3e966e"}};
        write(path, QJsonDocument(live).toJson());
        QTRY_COMPARE(theme.accent(), QColor("#a3debc"));
        QCOMPARE(theme.background(), QColor("#151820"));
        const auto first = theme.glass();
        // Incomplete publications cannot turn existing rows into invalid colors.
        write(path, "{\"accent\": \"#fff\"}");
        QTest::qWait(120);
        QCOMPARE(theme.glass(), first);
        live.insert("base", "#ffffff");
        live.insert("deep", "#fafafa");
        live.insert("accent", "#100c27");
        live.insert("reflection", "#e69af1");
        write(path, QJsonDocument(live).toJson());
        QTRY_COMPARE(theme.glass().value("reflection").value<QColor>(), QColor("#e69af1"));
        QVERIFY(luminance(theme.background()) < .035);
        QVERIFY(luminance(theme.darkBackground()) < .035);
        QVERIFY(contrast(theme.accent(), QColor("#41414a")) >= 4.5);
        QVERIFY(contrast(theme.accentForeground(), theme.accent()) >= 4.5);
        QVERIFY(contrast(theme.secondaryForeground(), theme.background()) >= 4.5);
        QVERIFY(QFile::remove(path));
        QTRY_COMPARE(theme.glass(), fallback);
    }

    void oneQueryPerReload() {
        const auto script = runtime("compositor");
        write(script, R"(#!/bin/sh
printf '%s\n' "$*" >> "$XDG_RUNTIME_DIR/queries"
printf '{"option":"decoration:rounding","int":19}\n\n'
printf '{"option":"animations:enabled","bool":true}\n\n'
printf '{"option":"decoration:blur:enabled","bool":true}\n'
)");
        QVERIFY(QFile::setPermissions(script, QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner));
        QLocalServer server;
        QVERIFY(server.listen(runtime("events")));
        // The test driver normally uses a software scene graph. This check
        // exercises just the theme flags, without creating any windows.
        qunsetenv("QT_QUICK_BACKEND");
        Theme theme(current(), nullptr, script, server.fullServerName(), Theme::Appearance::Glass);
        QTRY_COMPARE(theme.radius(), 19);
        QVERIFY(!theme.solid());
        QVERIFY(!theme.reducedMotion());
        QTRY_VERIFY(server.hasPendingConnections());
        QScopedPointer<QLocalSocket> connection(server.nextPendingConnection());
        const auto query = QByteArray("-j --batch getoption decoration:rounding ; getoption animations:enabled ; getoption decoration:blur:enabled\n");
        QFile requests(runtime("queries"));
        QVERIFY(requests.open(QIODevice::ReadOnly));
        QCOMPARE(requests.readAll(), query);
        qputenv("FIBLY_FILES_SOLID", "1");
        qputenv("FIBLY_FILES_REDUCED_MOTION", "1");
        connection->write("configreloaded>>\n");
        connection->flush();
        QTRY_VERIFY(theme.solid() && theme.reducedMotion());
        QCOMPARE(requests.readAll(), query);
    }
};

QTEST_MAIN(FilesTheme)
#include "FilesTheme.moc"
