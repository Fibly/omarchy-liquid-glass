import QtQuick
import "../components/launcher/Providers.js" as Providers
import "../components/launcher/WebApps.js" as Sites

Item {
    property int checks: 0
    function equal(actual, expected) {
        checks++
        if (actual !== expected) throw Error("Case " + checks + ": " + actual + " != " + expected)
    }
    Timer {
        interval: 10
        running: true
        onTriggered: {
            try {
                const pairs = [
                    [" GitHub.com ", "https://GitHub.com"],
                    ["site.example.org:8443/Case/Path?q=Hi%20There#Doc", "https://site.example.org:8443/Case/Path?q=Hi%20There#Doc"],
                    ["https://site.org/Two Words", "https://site.org/Two%20Words"],
                    ["example.org/Project Notes/α#Part 2", "https://example.org/Project%20Notes/α#Part%202"],
                    ["example.org?q=a b&x=1", "https://example.org?q=a%20b&x=1"],
                    ["localhost:3000/Docs", "http://localhost:3000/Docs"],
                    ["preview.localhost:3001", "http://preview.localhost:3001"],
                    ["127.0.0.1:8080", "http://127.0.0.1:8080"],
                    ["10.10.1.20:443/path", "https://10.10.1.20:443/path"],
                    ["[::1]:4000/a b", "http://[::1]:4000/a%20b"],
                    ["[2001:db8::42]/Read", "https://[2001:db8::42]/Read"],
                    ["bücher.de/Über", "https://bücher.de/Über"],
                    ["日本語.jp/資料", "https://日本語.jp/資料"],
                    ["例え。テスト", "https://例え。テスト"],
                    ["http://example.org", "http://example.org"],
                    ["https://intranet/Status", "https://intranet/Status"],
                    ["xn--bcher-kva.de", "https://xn--bcher-kva.de"]
                ]
                for (const p of pairs) equal(Providers.address(p[0]), p[1])
                for (const term of ["", "a", "google", "example.org help", "two words",
                        "3.14", "2 + 2", "bad!host.net", "no..net", "-abc.de", "user@example.org",
                        "127.0.0.256", "example.org:65536", "example.org:ten", "abc\\def.org",
                        "https://", "https:///folder", "file:///tmp/example", "a.org/\nsecond", "docs search plan",
                        "youtube search waves", "localhost:abc", "a".repeat(64) + ".org", "example.org:123456"])
                    equal(Providers.address(term), "")
                equal(Sites.match("youtube.com"), null)
                equal(Sites.isBareAlias("yt"), true)
                equal(Sites.match("yt cats & dogs").slice(-1)[0].value, "https://www.youtube.com/results?search_query=cats%20%26%20dogs")
                equal(Sites.match("Google    Docs search Road Map")[0].value, "https://drive.google.com/drive/search?q=type%3Adocument%20Road%20Map")
                equal(Sites.match("gmail search A/B")[0].value, "https://mail.google.com/mail/#search/A%2FB")
                equal(Sites.match("twitch @example")[0].value, "https://www.twitch.tv/example")
                equal(Providers.calculate("2+2"), "4")
                equal(Providers.calculate("2 × (4 + 5)"), "18")
                equal(Providers.calculate("1/0"), null)
                equal(Providers.calculate("(()"), null)
                equal(Providers.calculate("example.com"), null)
                console.info("Launcher checks passed", checks)
                Qt.exit(0)
            } catch (error) {
                console.error(error)
                Qt.exit(1)
            }
        }
    }
}
