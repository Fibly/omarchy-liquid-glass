pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Commons as Commons
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import "Providers.js" as Providers
import "WebApps.js" as WebApps
import "NativeMenu" as NativeMenu

ShellRoot {
    id: root
    property bool opened: false
    property bool mapped: false
    readonly property int fadeInMs: Commons.Style.duration(92)
    readonly property int fadeOutMs: Commons.Style.duration(66)
    property ShellScreen targetScreen
    property var pending: null
    property string query: ""
    property var appUsage: ({})
    property var pins: []
    readonly property bool homeView: tab === 0 && !exploring && !filterOpen && !query.length && favorites.length > 0
    readonly property var applications: indexApplications(DesktopEntries.applications.values)
    readonly property var favorites: applications.slice().sort(byUsage).slice(0, 5)
    property color flash: wall.colors.flash || accent
    Behavior on flash { enabled: root.opened; ColorAnimation { duration: Commons.Style.duration(220) } }
    readonly property color secondary: Qt.tint(rim, alpha(accent, .28))

    readonly property string sans: "Adwaita Sans"
    property var palette: ({})
    readonly property string home: Quickshell.env("HOME")
    readonly property string state: home + "/.local/state/omarchy/current"
    // The desktop theme also supplies hicolor symlinks. Prefer the apps'
    // own icons here, without changing GTK, Qt or the rest of Omarchy.
    property var appIcons: ({})
    function appIconUrl(name) {
        if (!name) return ""
        if (name.startsWith("/")) return Commons.Util.fileUrl(name)
        if (name.startsWith("file:") || name.startsWith("image:")) return name
        if (Object.prototype.hasOwnProperty.call(appIcons, name))
            return Commons.Util.fileUrl(appIcons[name])
        return Quickshell.iconPath(name, true)
    }
    Process {
        id: stockIcons
        // Scan once at startup, then only when the installed app list changes.
        command: ["bash", "-c", [
            'shopt -s nullglob',
            'IFS=: read -ra dirs <<< "${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"',
            'for base in "${XDG_DATA_HOME:-$HOME/.local/share}" "${dirs[@]}"; do',
            '  icons="$base/icons/hicolor"',
            '  for f in "$icons/scalable/apps/"*.svg "$icons"/{1024,512,256,192,128,96,72,64,48,32,24,22,16}x*/apps/*.png "$base"/pixmaps/*.{svg,png}; do',
            '    [[ -f "$f" && ( ! -L "$f" || ! "$f" -ef "$HOME/.local/state/omarchy/current/icons/${f##*/}" ) ]] && printf "%s\\n" "$f"',
            '  done',
            'done',
            'for f in /usr/share/icons/AdwaitaLegacy/48x48/{legacy/accessories-text-editor,mimetypes/application-x-executable}.png; do',
            '  [[ -f "$f" ]] && printf "%s\\n" "$f"',
            'done'
        ].join("\n")]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const icons = Object.create(null)
                for (const file of text.split("\n")) {
                    if (!file) continue
                    const name = file.slice(file.lastIndexOf("/") + 1, -4)
                    if (!icons[name]) icons[name] = file
                }
                if (!icons['text-editor']) icons['text-editor'] = icons['accessories-text-editor'] || ''
                root.appIcons = icons
            }
        }
    }
    Connections {
        target: DesktopEntries.applications
        function onValuesChanged() { refreshIcons.restart() }
    }
    Timer {
        id: refreshIcons
        interval: 250
        onTriggered: stockIcons.running = true
    }
    Wallpaper { id: wall; path: root.state + "/background"; active: root.mapped }
    readonly property color bg: wall.colors.base || palette.background || "#211a2c"
    readonly property color deep: wall.colors.deep || "#120e1e"
    readonly property color rim: wall.colors.rim || "#f3eaff"
    readonly property color fg: wall.colors.text || "#faf5ff"
    property color accent: wall.colors.accent || palette.accent || "#cbb6fa"
    property color reflection: wall.colors.reflection || "#bdb3ff"
    Behavior on reflection { enabled: root.opened; ColorAnimation { duration: Commons.Style.duration(270) } }
    Behavior on accent { enabled: root.opened; ColorAnimation { duration: Commons.Style.duration(270) } }
    property color glow: wall.colors.glow || "#ab77fb"
    Behavior on glow { enabled: root.opened; ColorAnimation { duration: Commons.Style.duration(250) } }
    readonly property color quiet: Qt.tint(rim, alpha(deep,.09))
    readonly property int rowHeight: 44
    property bool filterOpen: false
    property bool hints: false
    readonly property var filterRows: tabs.map((label, index) =>
        row(label, "", "FILTER", label, "filter", index)).concat([shortcuts[11]])
    function toggleFilters() {
        filterOpen = !filterOpen
        if (filterOpen) resultsList.currentIndex = tab
        search.forceActiveFocus()
    }
    property bool exploring: false
    property int favoriteIndex: -1
    property int hoverIndex: -1
    onHomeViewChanged: { favoriteIndex = -1; hoverIndex = -1 }
    function resetHome() {
        exploring = false
        favoriteIndex = -1
        switchTab(0, "")
    }
    function browse() {
        exploring = true
        search.forceActiveFocus()
    }
    function stepFavorite(step) {
        if (!favorites.length) return
        const n = favorites.length
        favoriteIndex = favoriteIndex < 0 ? (step < 0 ? n-1 : 0) : (favoriteIndex + step + n) % n
    }
    readonly property var tabs: ["All", "Apps", "Windows", "Web", "Tools", "Settings"]
    property int tab: 0
    readonly property string hint: ["Search apps or websites…", "Search apps…", "Search windows…",
        "Search the web…", "Search tools…", "Search settings…"][tab]
    readonly property var shortcuts: [
        row("Ask Pi", "Start a terminal session", "PI", "Pi", "prefix", "pi "),
        row("Search the web", "Open a query or URL", "WEB", "Web", "prefix", "web "),
        row("Calculator", "Evaluate an expression", "MATH", "Math", "prefix", "= "),
        row("Web Apps", "YouTube, Twitch, Drive and more", "WEB", "Web", "prefix", "web apps"),
        row("Clipboard History", "Find something you copied", "SYSTEM", "Clipboard", "command", ["omarchy-menu-clipboard"]),
        row("Omarchy Menu", "Appearance, setup and system", "SYSTEM", "Settings", "command", ["omarchy-menu", "summon"]),
        row("Keyboard Shortcuts", "Browse Hyprland bindings", "SYSTEM", "⌨", "command", ["omarchy-menu-keybindings"]),
        row("Unit Converter", "Length, weight, temperature and more", "UNITS", "Convert", "prefix", "convert "),
        row("World Clock", "Find the local time in a city", "TIME", "Clock", "prefix", "time "),
        row("Color Inspector", "Preview hex and copy RGB or HSL", "COLOR", "Color", "prefix", "#"),
        row("Emoji Picker", "Find and copy an emoji", "SYSTEM", "☺", "command", ["omarchy-menu-emoji"]),
        row("Launcher Help", "Shortcuts and examples", "HELP", "Help", "prefix", "?")
    ]
    readonly property var quickActions: [shortcuts[0], shortcuts[2], shortcuts[7], shortcuts[8], shortcuts[4]]
    readonly property var commands: [
        row("All Apps", "Browse installed applications", "APPS", "Apps", "browse", 1),
        row("Switch Window", "Find an open window", "WINDOWS", "Windows", "prefix", "@ "),
        row("Settings", "Search Omarchy settings", "SYSTEM", "Settings", "prefix", "> ")
    ].concat(shortcuts)
    readonly property var help: [
        ["Apps", "Ctrl + Tab   ·   Cycle filters", "Apps"], ["12 mi to km", "Convert units", "Convert"], ["time Tokyo", "Look up a local time", "Clock"],
        ["#cbb6fa", "Copy a color code", "Color"], ["= 84 * 15%", "Calculate and copy", "Math"],
        ["@ ", "Switch windows", "Windows"], ["> theme", "Find a setting", "Settings"],
        ["yt nebula", "Search YouTube", "Web"], ["web apps", "Browse site shortcuts", "Web"],
        ["github", "Ctrl + Enter opens github.com", "Web"],
        ["pi ", "Start a Pi prompt", "Pi"]
    ].map(x => row(x[0], x[1], "HELP", x[2], x[0] === "Apps" ? "browse" : "prefix", x[0] === "Apps" ? 1 : x[0], "Try an example"))
    property date now: new Date()
    property var times: []
    readonly property bool timeMode: (tab === 0 || tab === 4) && /^(time|clock)(\s|$)/i.test(query.trim())
    property int timeMinute: -1
    function refreshTime() {
        now = new Date()
        const minute = Math.floor(now.getTime() / 60000)
        if (minute !== timeMinute && !zones.running) {
            timeMinute = minute
            zones.running = true
        }
    }
    onTimeModeChanged: if (timeMode && mapped) {
        if (timeMinute !== Math.floor(Date.now() / 60000)) times = []
        refreshTime()
    }
    Timer {
        running: root.mapped && root.timeMode
        interval: 60010 - (root.now.getTime() % 60000)
        repeat: true
        onTriggered: root.refreshTime()
    }
    Process {
        id: zones
        command: ["/usr/bin/python3", decodeURIComponent(Qt.resolvedUrl("zones.py").toString().slice(7))]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.times = JSON.parse(text) }
                catch (_) { root.times = []; root.timeMinute = -1 }
            }
        }
    }
    function timeRows(term) {
        if (!times.length) return [row(zones.running ? "Loading cities…" : "Clock unavailable", "", "TIME", "Clock", "hint", null)]
        const matches = times.filter(x => !term || (x[0] + " " + x[1]).toLowerCase().includes(term))
        return matches.slice(0, term ? 60 : 6).map(x =>
            Object.assign(row(x[0], x[3], "TIME", "Clock", "copy", x[2], "World clock"), {zone: x[1]}))
    }
    function switchTab(index, term) {
        filterOpen = false
        exploring = false
        tab = (index + tabs.length) % tabs.length
        search.text = term !== undefined ? term : query === "?" ? "" : search.text.replace(/^\s*[@>]\s*/, "")
        search.cursorPosition = search.length
        search.forceActiveFocus()
    }
    function instructions() { switchTab(0, query === "?" ? "" : "?") }
    // Reuse the installed menu's definitions, translations, guards and providers.
    // Its own overlay stays closed; submenu results open in the real Omarchy shell.
    NativeMenu.Menu {
        id: omarchyMenu
        omarchyPath: Quickshell.env("OMARCHY_PATH") || "/usr/share/omarchy"
        visible: false
    }
    // Only refresh dynamic settings once per search session. Filtering the
    // invisible native panel would create a second list on every keystroke.
    property bool providersReady: false
    readonly property bool needsSettings: opened && !filterOpen && (tab === 5 ||
        (tab === 0 && !!query.trim() && !/^\s*(@|#|=|[?]|(?:pi|time|clock|convert|web)(?:\s|$)|https?:\/\/)/i.test(query)))
    Timer {
        id: settingsDelay
        running: root.needsSettings && !root.providersReady && !Providers.address(root.query)
        interval: root.tab === 5 || root.query.trim().startsWith(">") ? 0 : 145
        onTriggered: {
            if (!root.needsSettings || Providers.address(root.query)) return
            root.providersReady = true
            omarchyMenu.evaluateGuards()
            for (const id of omarchyMenu.itemOrder) omarchyMenu.invalidateVolatileProvider(id)
            omarchyMenu.loadProvidersForSearch()
        }
    }
    onQueryChanged: if (needsSettings && !providersReady && !Providers.address(query)) settingsDelay.restart()
    // Coalesce multi-property updates from the menu and its guard batch.
    property var settings: []
    Timer { id: reindex; interval: 26; onTriggered: root.indexSettings() }
    Connections {
        target: omarchyMenu
        function onProviderRevisionChanged() { root.providersReady = false }
        function onItemOrderChanged() { if (!reindex.running) reindex.start() }
        function onItemsChanged() { if (!reindex.running) reindex.start() }
        function onCheckedResultsChanged() { if (!reindex.running) reindex.start() }
        function onDisabledResultsChanged() { if (!reindex.running) reindex.start() }
        function onWhenResultsChanged() { if (!reindex.running) reindex.start() }
    }
    Component.onCompleted: reindex.start()
    readonly property var rows: !mapped ? [] : filterOpen ? filterRows : results(query, tab)
    readonly property var selected: resultsList.currentIndex >= 0 ? rows[resultsList.currentIndex] : null

    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }
    function row(title, detail, type, mark, action, value, section) {
        return { title, detail, type, mark, action, value, section: section || "Commands" }
    }
    function byUsage(a, b) {
        return a.pin - b.pin || b.count - a.count || a.order - b.order
    }
    function indexApplications(apps) {
        const index = []
        for (const app of apps) {
            if (app.noDisplay || !app.name) continue
            const name = app.name
            const generic = app.genericName || ""
            const pin = pins.indexOf(app.id)
            const item = row(name, generic === name ? "" : generic, "APP", "◇", "app", app, "Applications")
            item.name = name.toLowerCase()
            // Ignore packaging prefixes in All. Typing "gith" should not
            // launch Pinta just because its ID starts with com.github.
            const id = String(app.id || "").toLowerCase()
            const keywords = item.name + " " + generic.toLowerCase() + " "
            item.terms = keywords + id.replace(/^(?:(?:io|com|org)\.(?:github|gitlab)|com|org|net|io|dev|app)\./, "")
            item.fullTerms = keywords + id
            item.pin = pin < 0 ? Infinity : pin
            item.count = launchCount(appUsage, app.id)
            index.push(item)
        }
        index.sort((a,b) => a.title.localeCompare(b.title))
        index.forEach((app,i) => app.order = i)
        return index
    }
    function applicationRows(search, includeNamespace) {
        if (!search) return applications
        const found = []
        const terms = search.split(/\s+/)
        for (const app of applications) {
            const score = Providers.rankIndexed(search, terms, app.name, includeNamespace ? app.fullTerms : app.terms)
            if (score >= 0) found.push(Object.assign({}, app, {score}))
        }
        return found.sort((a, b) => a.score - b.score || byUsage(a,b))
    }
    function togglePin(app) {
        if (!app?.id) return
        const next = pins.filter(id => id !== app.id && DesktopEntries.byId(id))
        if (!pins.includes(app.id)) {
            if (next.length >= 5) {
                notice.text = "Unpin an app first"
                clearNotice.restart()
                return
            }
            next.push(app.id)
        }
        notice.text = next.includes(app.id) ? "Pinned" : "Unpinned"
        clearNotice.restart()
        if (!homeView && selected?.value === app) rememberSelection()
        const choice = homeView && favoriteIndex >= 0 ? favorites[favoriteIndex]?.value : null
        pins = next
        if (choice) favoriteIndex = favorites.findIndex(x => x.value === choice)
        pinsFile.setText(JSON.stringify(next))
    }
    function windows(term) {
        const list = []
        for (const top of Hyprland.toplevels.values) {
            const win = top.wayland
            if (!win || win.parent) continue
            const title = win.title || win.appId || "Window"
            const detail = (win.appId || "") + (top.workspace ? "  ·  Workspace " + top.workspace.name : "")
            const score = Providers.rank(term, title, detail)
            if (score >= 0) list.push(Object.assign(row(title, detail, "WINDOW", "▣", "window", win, "Open windows"),
                {score, active: win.activated, icon: DesktopEntries.byId(win.appId)?.icon || ""}))
        }
        return list.sort((a,b) => a.score - b.score || Number(a.active) - Number(b.active))
    }
    function launchCount(usage, id) {
        const count = usage[id]
        return Number.isSafeInteger(count) && count > 0 ? count : 0
    }
    function indexSettings() {
        const index = []
        for (const id of omarchyMenu.itemOrder) {
            if (id === "root") continue
            const entry = omarchyMenu.item(id)
            if (!entry || entry.kind === "app" || omarchyMenu.isDisabled(entry) || !omarchyMenu.isVisible(entry)) continue
            const item = row(omarchyMenu.labelFor(entry), omarchyMenu.parentPathFor(id), "SYSTEM",
                             entry.icon, "omarchy", id, "Omarchy Settings")
            item.iconFont = entry.iconFont || omarchyMenu.fontFamily
            index.push({entry, item, path: omarchyMenu.pathFor(id),
                top: !id.includes(".") && entry.kind === "menu",
                name: omarchyMenu.nameSearchText(entry),
                words: String(entry.description || "").toLowerCase().split(/\s+/)})
        }
        settings = index
    }
    function settingsRows(query) {
        const matches = []
        const terms = query.toLowerCase().split(/\s+/)
        for (const x of settings) {
            if (!query ? !x.top : !terms.every(t => x.name.includes(t) || x.words.includes(t))) continue
            matches.push({item: x.item, path: x.path, score: omarchyMenu.searchScore(x.entry, query)})
        }
        matches.sort((a, b) => a.score - b.score || a.path.localeCompare(b.path))
        return matches.map(x => x.item)
    }
    function webRow(text, url) {
        const item = row(url ? "Open URL" : "Search the web", url || text, "WEB", "Web", "web",
            url || "https://www.google.com/search?q=" + encodeURIComponent(text), "Web")
        // Only complete a bare host on an explicit shortcut in a web row.
        if (!url && /^[a-z](?:[a-z0-9-]{0,61}[a-z0-9])?$/i.test(text))
            item.completion = "https://" + text.toLowerCase() + ".com"
        return item
    }
    function results(raw, tab) {
        const q = raw.trim()
        const search = q.toLowerCase()
        if (tab === 1) return applicationRows(search, true)
        if (tab === 2 || (tab === 0 && q.startsWith("@"))) return windows(search.replace(/^@\s*/, ""))
        if (tab === 5 || (tab === 0 && q.startsWith(">"))) return settingsRows(q.replace(/^>\s*/, ""))
        if (!q && tab === 0) return homeView ? [] : favorites.concat(quickActions)
        const url = Providers.address(q)
        if (url) return [webRow(q, url)]
        const siteActions = tab === 4 ? null : WebApps.match(q || "web apps")
        if (tab === 3 && !siteActions)
            return [webRow(q, "")]
        if (q === "?") return help
        if (timeMode) return timeRows(search.replace(/^(time|clock)\s*/, ""))
        if (q.startsWith("#")) {
            const colors = Providers.swatch(q)
            return colors ? colors.map(code => Object.assign(row(code, "", "COLOR", "Color", "copy", code, "Color inspector"), {swatch: colors[2]}))
                : [row("Enter a hex color", "Try #cbb6fa or #a7f", "COLOR", "Color", "hint", null)]
        }
        const conversion = Providers.convert(search.replace(/^convert\s+/, ""))
        if (conversion) return [row(conversion, q.replace(/^convert\s+/i, ""), "UNITS", "Convert", "copy", conversion, "Unit converter")]
        if (/^convert(\s|$)/.test(search))
            return [row("Enter a conversion", "Try 5 mi to km, 72 F to C or 2 GiB to MB", "UNITS", "Convert", "hint", null)]
        if (tab === 4 && !q) return [7, 8, 9, 2, 4, 10, 0, 1, 3, 5, 6, 11].map(i => shortcuts[i])
        const webRows = siteActions && siteActions.map(item => {
            const directory = item.action === "prefix" && item.title === item.site.name
            const key = directory ? item.site.aliases[item.site.aliases.length - 1] : item.value
            const detail = directory ? ({yt: "Videos, channels and playlists", twitch: "Streams and channels", drive: "Files and shared folders",
                docs: "Documents", sheets: "Spreadsheets", gmail: "Inbox and starred messages", calendar: "Today’s schedule"})[key] : item.detail
            return Object.assign(row(item.title, detail || item.detail, "WEB APP", item.site.mark, item.action, item.value, "Web Apps"),
                {webIcon: item.site.icon, key: key, directory: directory})
        })
        if (webRows && (tab === 3 || !WebApps.isBareAlias(q))) return webRows
        const mode = q.match(/^(pi|web)(?:\s+|$)/i)
        if (mode) {
            const tail = q.slice(mode[0].length).trim()
            if (mode[1].toLowerCase() === "pi")
                return [tail ? row("Send to Pi", tail, "PI", "Pi", "pi", tail) : shortcuts[0]]
            return [tail ? webRow(tail, Providers.address(tail)) : shortcuts[1]]
        }
        const math = q.startsWith("=") || (/^[\d.\s()+\-*/^%eE×÷−]+$/.test(q) && /\d/.test(q) && /[+\-*/^%×÷−]/.test(q))
        if (math) {
            const expr = q.startsWith("=") ? q.slice(1).trim() : q
            if (!expr) return [row("Enter an expression", "Try (48 × 1.2) / 3", "MATH", "Math", "hint", null)]
            const answer = Providers.calculate(expr)
            return [answer !== null ? row(answer, expr, "MATH", "Math", "copy", answer) : row("Incomplete or invalid expression", "Use numbers, parentheses and + − × ÷ ^ %", "MATH", "Math", "hint", null)]
        }
        const matched = commands.map(x => Object.assign({}, x, {score: Providers.rank(search, x.title, x.detail)}))
            .filter(x => x.score >= 0).sort((a,b) => a.score - b.score)
        if (tab === 4) return matched
        const applications = applicationRows(search, false)
        const settings = settingsRows(q)
        if (webRows) {
            const siteName = siteActions[0].site.name.toLowerCase()
            return webRows.concat(applications.filter(app => app.title.toLowerCase() !== siteName), settings)
        }
        const appsFirst = applications.length && (!matched.length || applications[0].score <= matched[0].score)
        const items = (appsFirst ? applications.concat(matched) : matched.concat(applications)).concat(windows(search))
        const web = webRow(q, "")
        // Avoid selecting install/remove actions while typing a website.
        // The Settings filter and explicit commands retain their full order.
        if (!items.length && web.completion && settings.length
                && settings.every(x => /^(install|remove)[.]/.test(x.value)))
            return [web].concat(settings)
        return items.concat(settings, [web])
    }
    function showPalette() {
        if (pending) return
        if (!mapped) {
            const monitor = Hyprland.focusedMonitor
            targetScreen = (monitor && Quickshell.screens.find(s => s.name === monitor.name)) || Quickshell.screens[0]
            if (!targetScreen) return
        }
        closeDelay.stop()
        // A reversed close reuses the same layer. Hyprland can clear a
        // new grab until the input region and keyboard owner are committed.
        panel.pendingFrames = mapped ? 2 : 0
        filterOpen = false
        hints = false
        exploring = false
        favoriteIndex = -1
        hoverIndex = -1
        tab = 0
        notice.text = ""
        search.text = ""
        mapped = true
        providersReady = false
        opened = true
        search.forceActiveFocus()
    }
    function hidePalette() {
        if (!opened) return
        opened = false
        closeDelay.restart()
        if (card.opacity <= 0) Qt.callLater(root.finishClosing)
    }
    function move(delta) {
        if (!rows.length) return
        resultsList.currentIndex = Math.max(0, Math.min(rows.length - 1, resultsList.currentIndex + delta))
        rememberSelection()
        resultsList.positionViewAtIndex(resultsList.currentIndex, ListView.Contain)
    }
    function activate(item) {
        if (!opened || !item || item.action === "hint" || pending) return
        if (item.action === "filter") {
            switchTab(item.value, query === "?" ? "" : undefined)
        } else if (item.action === "browse") {
            switchTab(item.value, "")
        } else if (item.action === "prefix") {
            switchTab(0, item.value)
        } else if (item.action === "copy") {
            run(["wl-copy", "--", item.value])
            hidePalette()
        } else {
            hidePalette()
            // Native overlays need the layer surface gone before taking focus.
            if (item.action === "omarchy" || item.action === "command" || item.action === "window")
                pending = item
            else Qt.callLater(() => root.dispatch(item))
        }
    }
    function run(command) {
        // env turns a missing executable into an ordinary non-zero exit.
        subprocess.createObject(root, { command: ["/usr/bin/env"].concat(command), running: true })
    }
    function dispatch(item) {
        if (item.action === "window") {
            if (item.value) item.value.activate()
        } else if (item.action === "app") {
            if (!item.value) return
            item.value.execute()
            const id = item.value.id
            if (id) {
                const updated = Object.assign(Object.create(null), appUsage)
                updated[id] = launchCount(appUsage, id) + 1
                appUsage = updated
                usageFile.setText(JSON.stringify(updated))
            }
        } else if (item.action === "web") run(["omarchy-launch-browser", item.value])
        else if (item.action === "webapp") run(["omarchy-launch-webapp", item.value])
        else if (item.action === "pi") {
            run(["omarchy-launch-terminal", home + "/.config/quickshell/command-palette/pi-prompt", item.value])
        } else if (item.action === "command") run(item.value)
        else if (item.action === "omarchy") {
            const entry = omarchyMenu.item(item.value)
            if (!entry || !omarchyMenu.isVisible(entry) || omarchyMenu.isDisabled(entry)) return
            if (entry.kind === "menu" || entry.kind === "link")
                run(["omarchy-menu", "summon", entry.kind === "link" ? entry.target : entry.id])
            else omarchyMenu.runAction(entry.action)
        }
    }
    function actionLabel(item) {
        if (!item || item.action === "hint") return ""
        if (item.action === "filter") return item.value === tab ? "✓" : ""
        if (item.action === "window") return "Switch"
        if (item.action === "browse") return "Browse apps"
        if (item.action === "copy") return item.type === "TIME" ? "Copy time" : "Copy result"
        if (item.action === "prefix") return item.type === "HELP" ? "Try it" : "Select"
        if (item.completion) return "Ctrl + Enter   ·   .com"
        if (item.action === "pi") return "Send to Pi"
        return "Open"
    }
    // Track keyboard intent across pin reordering, new provider rows and clock ticks.
    property var navigation: null
    function rememberSelection() {
        navigation = {query, tab, filterOpen, item: rows[resultsList.currentIndex]}
    }
    function sameItem(a, b) {
        if (!a || !b || a.action !== b.action || a.type !== b.type) return false
        if (a.type === "TIME") return a.zone === b.zone
        return a.value === b.value
    }
    // A burst of keystrokes can arrive in one event loop turn. Build
    // delegates once for the last query, flushing before keyboard actions.
    property bool resultsPending: false
    onRowsChanged: {
        resultsPending = true
        Qt.callLater(root.syncResults)
    }
    function syncResults() {
        if (!resultsPending) return
        resultsPending = false
        resultsList.model = rows
        const nav = navigation
        if (nav && nav.query === query && nav.tab === tab && nav.filterOpen === filterOpen) {
            const next = rows.findIndex(x => sameItem(x, nav.item))
            if (next >= 0) {
                resultsList.currentIndex = next
                resultsList.positionViewAtIndex(next, ListView.Contain)
                return
            }
        }
        navigation = null
        resultsList.currentIndex = rows.length ? 0 : -1
        resultsList.positionViewAtBeginning()
    }

    Component {
        id: subprocess
        Process {
            onExited: (code, status) => {
                if (code !== 0 || status !== 0)
                    Quickshell.execDetached(["notify-send", "Command palette", "Could not run " + command[1] + "."])
                destroy()
            }
        }
    }
    function togglePalette() {
        if (opened) hidePalette()
        else showPalette()
    }
    // Only the installed palette owns this per-user, per-display endpoint.
    // Requests are fixed verbs and carry no arguments or shell commands.
    readonly property string runtimeDir: Quickshell.env("XDG_RUNTIME_DIR")
    readonly property string displayId: (Quickshell.env("WAYLAND_DISPLAY") || "default").split("/").pop()
    // Super+Space arrives over Wayland, without a shell or IPC client.
    // Leave the socket and the IPC command available to scripts and to
    // the cold-start path. Only the installed palette registers the key.
    readonly property bool installedPalette: runtimeDir !== "" && Quickshell.shellDir === home + "/.config/quickshell/command-palette"
    FileView {
        id: shortcutOwner
        path: root.installedPalette ? root.runtimeDir + "/fibly-palette-" + root.displayId + ".pid" : ""
        printErrors: false
    }
    Loader {
        active: root.installedPalette
        sourceComponent: GlobalShortcut {
            appid: "fibly"
            name: "palette"
            description: "Toggle command palette"
            onPressed: root.togglePalette()
            Component.onCompleted: Qt.callLater(function() {
                shortcutOwner.setText(String(Quickshell.processId) + "\n")
            })
        }
    }
    SocketServer {
        active: root.installedPalette
        path: root.runtimeDir + "/fibly-palette-" + root.displayId + ".sock"
        handler: Socket {
            id: client
            property bool replied: false
            parser: SplitParser {
                splitMarker: "\n"
                onRead: data => {
                    if (client.replied) return
                    client.replied = true
                    if (data === "toggle") root.togglePalette()
                    client.write((data === "toggle" || data === "ping") ? "OK\n" : "SKIP\n")
                    client.flush()
                    client.connected = false
                }
            }
        }
    }
    IpcHandler {
        target: "palette"
        function toggle(): void { root.togglePalette() }
        function close(): void { root.hidePalette() }
    }
    Timer { id: clearNotice; interval: 1800; onTriggered: notice.text = "" }
    FileView {
        id: pinsFile
        path: (Quickshell.env("XDG_STATE_HOME") || root.home + "/.local/state") + "/astral-pins.json"
        blockLoading: true
        printErrors: false
        onSaveFailed: { notice.text = "Could not save pins"; clearNotice.restart() }
        Component.onCompleted: {
            try {
                const ids = JSON.parse(text() || "[]")
                if (Array.isArray(ids)) root.pins = ids.filter((x, i) => typeof x === "string" && x.length && ids.indexOf(x) === i).slice(0, 5)
            } catch (error) { console.warn("Could not read pins", error) }
        }
    }
    FileView {
        id: usageFile
        path: (Quickshell.env("XDG_STATE_HOME") || root.home + "/.local/state") + "/astral-app-usage.json"
        blockLoading: true
        printErrors: false
        onSaveFailed: error => console.warn("Could not save Astral app usage:", error)
        Component.onCompleted: {
            try {
                const saved = JSON.parse(text() || "{}")
                if (saved && typeof saved === "object" && !Array.isArray(saved)) root.appUsage = saved
            } catch (error) { console.warn("Could not read Astral app usage:", error) }
        }
    }
    FileView {
        id: theme
        path: root.state + "/theme/colors.toml"
        watchChanges: true
        onFileChanged: reload()
        printErrors: false
        onLoaded: root.palette = Providers.colors(text())
        onLoadFailed: root.palette = ({})
    }
    FileView {
        path: root.state + "/theme.generation"
        watchChanges: true
        printErrors: false
        onFileChanged: { reload(); theme.reload() }
    }
    // Follow the actual last frame instead of racing it with a fixed
    // timeout. The fallback is only for a monitor that stopped presenting.
    function finishClosing() {
        if (opened || !mapped) return
        closeDelay.stop()
        transition.running = false
        card.reveal = 0
        mapped = false
        search.clear()
        tab = 0
        filterOpen = false
        exploring = false
        const item = pending
        pending = null
        if (item) Qt.callLater(() => root.dispatch(item))
    }
    Timer {
        id: closeDelay
        interval: root.fadeOutMs ? 220 : 1
        onTriggered: {
            // Qt timers can advance faster than the display clock.
            const age = Date.now() - transition.epoch
            if (transition.running && age >= 0 && age < transition.span) restart()
            else root.finishClosing()
        }
    }

    component LabelText: Text {
        color: root.fg
        font.family: root.sans
        font.pixelSize: 14
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }
    // A single card-size Wayland surface supplies the optics and the UI.
    // Its hit mask follows the card. The grab dismisses outside clicks.
    PanelWindow {
        id: panel
        screen: root.targetScreen
        visible: root.mapped
        anchors.top: true
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "omarchy-command-palette"
        WlrLayershell.keyboardFocus: root.opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        readonly property real space: root.targetScreen ? root.targetScreen.height : 960
        margins.top: Math.round(Math.max(10, Math.min((space - 224)*.382,space - card.fullHeight - 10)))
        implicitWidth: Math.min(648,Math.max(1,(root.targetScreen ? root.targetScreen.width : 1440) - 24))
        // Keep one buffer throughout a search. Resizing the Wayland surface
        // can stretch the preceding frame while the new buffer is in flight.
        // The mask below still tracks only the visible card.
        implicitHeight: card.fullHeight
        mask: Region { item: root.opened ? card : null }
        // The first swap on a reversal may belong to the previous close.
        // Restore keyboard focus immediately, but wait for the reopened
        // input region to reach Hyprland before grabbing outside clicks.
        property int pendingFrames: 0
        readonly property bool waitForCommit: pendingFrames > 0
        Connections {
            target: panel.contentItem.Window.window
            enabled: panel.waitForCommit
            function onFrameSwapped() {
                if (root.opened && panel.pendingFrames > 0 && panel.contentItem.Window.window?.active)
                    panel.pendingFrames--
            }
        }
        Timer {
            interval: 80
            running: root.opened && panel.waitForCommit
            onTriggered: panel.pendingFrames = 0
        }
        HyprlandFocusGrab {
            active: root.opened && panel.backingWindowVisible && !panel.waitForCommit
            windows: [panel]
            onCleared: if (root.opened && !panel.waitForCommit) root.hidePalette()
        }
        Rectangle {
            id: card
            width: panel.implicitWidth
            readonly property int fullHeight: Math.min(404, Math.max(1,panel.space - 20))
            readonly property bool narrow: width < 490
            readonly property int gutter: narrow ? 15 : 24
            readonly property int barHeight: narrow ? 63 : 76
            readonly property int goal: Math.min(fullHeight, barHeight + (root.homeView ? (narrow ? 119 : 148) : 20 + Math.max(1,root.rows.length)*root.rowHeight))
            height: goal
            Behavior on height {
                enabled: root.mapped
                NumberAnimation { duration: Commons.Style.duration(98); easing.type: Easing.OutCubic }
            }
            radius: narrow ? 23 : 30
            antialiasing: true
            // The search list has smaller text and needs slightly more ink.
            property real homeMix: root.homeView ? 1 : 0
            Behavior on homeMix {
                enabled: root.mapped
                NumberAnimation { duration: Commons.Style.duration(87); easing.type: Easing.OutCubic }
            }
            readonly property real density: .688 - .118 * homeMix
            gradient: Gradient {
                GradientStop { position: 0; color: root.alpha(root.bg, card.density) }
                GradientStop { position: 1; color: root.alpha(root.deep, card.density + .07) }
            }
            // Drive the glass, text and icons together. Reverse from the
            // current frame, including when toggled before the first swap.
            property real reveal: 0
            opacity: reveal
            scale: .988 + .012 * reveal
            transformOrigin: Item.Top
            onRevealChanged: if (!root.opened && reveal <= 0) Qt.callLater(root.finishClosing)
            Connections {
                target: root
                function onOpenedChanged() { transition.begin(root.opened) }
            }
            FrameAnimation {
                id: transition
                running: false
                property real initial: 0
                property real goal: 0
                property double epoch: 0
                property real span: 0
                function begin(show) {
                    if (show && card.reveal === 0) card.reveal = .16
                    initial = card.reveal
                    goal = show ? 1 : 0
                    epoch = Date.now()
                    span = (show ? root.fadeInMs : root.fadeOutMs) * Math.sqrt(Math.abs(goal - initial))
                    running = span > 8
                    if (!running) card.reveal = goal
                }
                onTriggered: {
                    const elapsed = Date.now() - epoch
                    const t = elapsed < 0 || Commons.Style.reduceMotion ? 1 : Math.min(1, elapsed / span)
                    const blend = goal ? 1 - Math.pow(1 - t, 3) : t*t*(3 - 2*t)
                    card.reveal = initial + (goal - initial)*blend
                    if (t >= 1) running = false
                }
            }
            MouseArea { anchors.fill: parent; onClicked: search.forceActiveFocus() }
            HoverHandler { id: panePointer; enabled: root.opened; blocking: false }
            Frost {
                anchors.fill: parent
                radius: card.radius
                rim: root.rim; glow: root.glow; reflection: root.reflection; flash: root.flash
                pointed: panePointer.hovered
                home: root.homeView
                open: root.opened
                pointerX: panePointer.hovered ? Math.max(0,Math.min(1,panePointer.point.position.x/width)) : .16
            }
            Item {
                id: bar
                width: parent.width; height: card.barHeight
                Item {
                    id: navIcon
                    anchors.verticalCenter: parent.verticalCenter
                    x: card.gutter
                    width: card.narrow ? 23 : 27; height: width
                    property real backMix: root.tab || root.exploring || root.query === "?" ? 1 : 0
                    Behavior on backMix {
                        enabled: root.mapped
                        NumberAnimation { duration: Commons.Style.duration(95); easing.type: Easing.OutCubic }
                    }
                    Glyph {
                        anchors.fill: parent
                        name: "Search"; opacity: 1 - navIcon.backMix
                        ink: back.containsMouse ? root.accent : root.rim
                    }
                    Glyph {
                        anchors.fill: parent
                        name: "Arrow"; rotation: 180; opacity: navIcon.backMix
                        ink: back.containsMouse || root.tab ? root.accent : root.rim
                    }
                    MouseArea {
                        id: back
                        Accessible.role: Accessible.Button
                        Accessible.name: root.homeView ? qsTr("Browse applications") : qsTr("Back to favorites")
                        Accessible.onPressAction: if (root.opened) root.homeView ? root.browse() : root.resetHome()
                        anchors.fill: parent; anchors.margins: -8
                        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: root.homeView ? root.browse() : root.resetHome()
                    }
                }
                TextField {
                    id: search
                    Accessible.name: placeholderText
                    Accessible.description: root.homeView ? qsTr("Use the arrow keys to choose a favorite")
                        : root.selected ? [root.selected.title,root.selected.detail].filter(Boolean).join(", ") : ""
                    focus: true
                    x: card.gutter + (card.narrow ? 34 : 43)
                    width: Math.max(1, (toast.visible ? toast.x : clear.x) - x - 8)
                    height: parent.height
                    background: null
                    padding: 0
                    color: root.fg
                    placeholderTextColor: root.rim
                    selectionColor: root.accent
                    selectedTextColor: root.deep
                    font.family: root.sans
                    font.pixelSize: card.narrow ? 18 : 22
                    font.letterSpacing: -.38
                    placeholderText: !root.tab && width < 275 ? "Apps or websites…" : root.hint
                    selectByMouse: true
                    onTextChanged: { root.filterOpen = false; root.query = text }
                    Keys.onReleased: event => {
                        if (event.key === Qt.Key_Control && !event.isAutoRepeat) root.hints = false
                    }
                    Keys.onPressed: event => {
                        if (root.resultsPending && (event.modifiers & Qt.ControlModifier ||
                            [Qt.Key_Enter, Qt.Key_Return, Qt.Key_Tab, Qt.Key_Down, Qt.Key_Up,
                             Qt.Key_PageUp, Qt.Key_PageDown].includes(event.key))) root.syncResults()
                        if (event.key === Qt.Key_Control) root.hints = true
                        if ((event.key === Qt.Key_Escape || (event.key === Qt.Key_Backspace && !text)) && root.filterOpen) {
                            root.filterOpen = false
                            event.accepted = true
                            return
                        }
                        if (event.modifiers & Qt.ControlModifier) {
                            if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                                root.switchTab(root.tab + (event.modifiers & Qt.ShiftModifier || event.key === Qt.Key_Backtab ? -1 : 1))
                                event.accepted = true
                                return
                            }
                            if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && root.selected?.completion
                                    && !(event.modifiers & (Qt.ShiftModifier | Qt.AltModifier | Qt.MetaModifier))) {
                                root.activate(root.webRow(root.query, root.selected.completion))
                                event.accepted = true
                                return
                            }
                            const app = root.homeView ? root.favorites[quick.choice] : root.selected
                            if (event.key === Qt.Key_P && app?.action === "app") {
                                root.togglePin(app.value)
                                event.accepted = true
                                return
                            }
                            if (root.homeView && event.key >= Qt.Key_1 && event.key <= Qt.Key_5) {
                                root.activate(root.favorites[event.key - Qt.Key_1])
                                event.accepted = true
                                return
                            }
                        }
                        if (root.homeView) {
                            switch (event.key) {
                            case Qt.Key_Left: case Qt.Key_Up: case Qt.Key_Backtab:
                                root.stepFavorite(-1); event.accepted = true; return
                            case Qt.Key_Right: case Qt.Key_Down: case Qt.Key_Tab:
                                root.stepFavorite(1); event.accepted = true; return
                            case Qt.Key_Return: case Qt.Key_Enter:
                                if (root.favoriteIndex < 0) root.browse()
                                else root.activate(root.favorites[root.favoriteIndex])
                                event.accepted = true; return
                            }
                        }
                        switch (event.key) {
                        case Qt.Key_F1: root.instructions(); break
                        case Qt.Key_Escape:
                            if (root.tab || root.exploring || root.query === "?") root.resetHome()
                            else root.hidePalette()
                            break
                        case Qt.Key_Backspace:
                            if (!text && (root.tab || root.exploring)) root.resetHome()
                            else return
                            break
                        case Qt.Key_Up: root.move(-1); break
                        case Qt.Key_Down: root.move(1); break
                        case Qt.Key_PageUp: root.move(-Math.max(1, Math.floor(resultsList.height / root.rowHeight) - 1)); break
                        case Qt.Key_PageDown: root.move(Math.max(1, Math.floor(resultsList.height / root.rowHeight) - 1)); break
                        case Qt.Key_Return:
                        case Qt.Key_Enter: root.activate(root.selected); break
                        case Qt.Key_Tab:
                            if (root.selected?.action === "prefix") root.activate(root.selected)
                            else root.move(1)
                            break
                        case Qt.Key_Backtab: root.move(-1); break
                        default: return
                        }
                        event.accepted = true
                    }
                }
                Glyph {
                    id: clear
                    visible: !!root.query
                    width: visible ? 18 : 0; height: 18
                    anchors.verticalCenter: parent.verticalCenter
                    x: filterButton.x - width - (visible ? 13 : 0)
                    name: "Close"; ink: clearHit.containsMouse ? root.fg : root.quiet
                    MouseArea {
                        Accessible.role: Accessible.Button
                        Accessible.name: qsTr("Clear search")
                        Accessible.onPressAction: if (root.opened) root.switchTab(root.tab, "")
                        id: clearHit; anchors.fill: parent; anchors.margins: -5
                        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: root.switchTab(root.tab, "")
                    }
                }
                Rectangle {
                    id: filterButton
                    x: parent.width - width - card.gutter + 6
                    anchors.verticalCenter: parent.verticalCenter
                    width: label.visible ? label.implicitWidth + 46 : 38; height: 36
                    radius: height/2
                    border.color: root.alpha(root.rim, filters.containsMouse || root.filterOpen ? .48 : .22)
                    color: root.filterOpen || root.tab ? root.alpha(root.glow,.24) : filters.containsMouse ? "#32ffffff" : "#12ffffff"
                    Behavior on color { ColorAnimation { duration: Commons.Style.duration(90) } }
                    LabelText {
                        id: label; x: 11
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.tab > 0 && !card.narrow
                        text: root.tabs[root.tab]; font.pixelSize: 13
                    }
                    Item {
                        id: filterMark
                        width: 21; height: width
                        anchors.right: parent.right; anchors.rightMargin: 9
                        anchors.verticalCenter: parent.verticalCenter
                        property real closeMix: root.filterOpen ? 1 : 0
                        Behavior on closeMix {
                            enabled: root.mapped
                            NumberAnimation { duration: Commons.Style.duration(95); easing.type: Easing.OutCubic }
                        }
                        Glyph {
                            anchors.fill: parent; name: "Tools"
                            opacity: 1 - filterMark.closeMix
                            ink: filters.containsMouse ? root.accent : root.rim
                        }
                        Glyph {
                            anchors.fill: parent; name: "Close"
                            opacity: filterMark.closeMix; ink: root.accent
                        }
                    }
                    MouseArea {
                        id: filters
                        Accessible.role: Accessible.Button
                        Accessible.name: qsTr("Search filters")
                        Accessible.onPressAction: if (root.opened) root.toggleFilters()
                        anchors.fill: parent; hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.toggleFilters()
                        ToolTip.visible: containsMouse && !root.filterOpen
                        ToolTip.delay: 850
                        ToolTip.text: "Search filters   ·   Ctrl + Tab"
                    }
                }
                Rectangle {
                    x: card.gutter - 4; y: parent.height - 1
                    width: parent.width - 2*x; height: 1
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: root.alpha(root.rim,.07) }
                        GradientStop { position: .5; color: root.alpha(root.rim,.37) }
                        GradientStop { position: 1; color: root.alpha(root.rim,.07) }
                    }
                }
            }
            Item {
                id: quick
                // Lay out the favorites at their resting size. Reveal them
                // only as there is room, without scaling their slot geometry.
                enabled: root.opened && root.homeView
                visible: opacity > 0
                clip: true
                readonly property real extent: card.narrow ? 119 : 148
                // Keep new result text from crossing the outgoing app labels.
                readonly property real fade: root.homeView ? card.homeMix : (card.homeMix - .5)*2
                opacity: Math.max(0, Math.min(1, fade, (height/extent - .50)*2))
                width: parent.width - 2*x; x: card.narrow ? 7 : 14
                y: bar.height
                height: Math.max(0, Math.min(extent, card.height - y))
                readonly property real slotWidth: width / Math.max(1,root.favorites.length)
                readonly property int choice: root.favoriteIndex >= 0 ? root.favoriteIndex : root.hoverIndex
                readonly property real centerY: extent*.40
                // A missing hover target is not slot zero. Stop at the
                // current position and fade there when the pointer leaves.
                property real cursorSlot: 0
                onChoiceChanged: {
                    track.stop()
                    if (choice < 0) return
                    if (halo.opacity < .10 || !visible || !root.opened || Commons.Style.reduceMotion)
                        cursorSlot = choice
                    else {
                        track.to = choice
                        track.start()
                    }
                }
                NumberAnimation {
                    id: track
                    target: quick; property: "cursorSlot"
                    duration: Commons.Style.duration(108); easing.type: Easing.OutCubic
                }
                Bloom {
                    id: halo
                    tint: root.flash
                    width: Math.max(1,Math.min(quick.slotWidth*1.19, quick.extent*1.08)); height: width
                    x: (quick.cursorSlot+.5)*quick.slotWidth - width/2
                    y: quick.centerY - height/2
                    opacity: quick.choice < 0 || !root.opened ? 0 : .88
                    scale: quick.choice < 0 ? .58 : 1
                    Behavior on scale { enabled: root.opened; NumberAnimation { duration: Commons.Style.duration(112); easing.type: Easing.OutCubic } }
                    Behavior on opacity { enabled: root.opened; NumberAnimation { duration: Commons.Style.duration(100); easing.type: Easing.OutQuad } }
                }
                Rectangle {
                    width: 22; height: 3; radius: 1.5
                    x: halo.x + (halo.width-width)/2
                    y: quick.extent*.86
                    opacity: halo.opacity
                    color: root.flash
                }
                Repeater {
                    model: root.favorites
                    Item {
                        id: app
                        required property var modelData
                        required property int index
                        readonly property bool highlighted: quick.choice === index
                        readonly property bool neighbor: quick.choice >= 0 && Math.abs(index-quick.choice) === 1
                        x: index * quick.slotWidth; width: quick.slotWidth
                        y: 8; height: quick.height - 16
                        readonly property real arrival: card.reveal
                        Image {
                            id: icon
                            source: root.appIconUrl(app.modelData.value?.icon || "") || root.appIconUrl("application-x-executable") || root.appIconUrl("application-default-icon")
                            fillMode: Image.PreserveAspectFit
                            sourceSize: Qt.size(144,144)
                            mipmap: true
                            transform: Translate { y: 6*(1-app.arrival) }
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: Math.min(62,quick.slotWidth*.59,quick.extent*.435); height: width
                            y: quick.centerY - height/2 - app.y - (app.highlighted ? 3 : app.neighbor ? .6 : 0)
                            property real zoom: hit.pressed ? .94 : app.highlighted ? 1.09 : app.neighbor ? 1.014 : 1
                            scale: zoom * (.96 + .04*app.arrival)
                            Behavior on zoom {
                                NumberAnimation { duration: Commons.Style.duration(hit.pressed ? 53 : 126); easing.type: Easing.OutCubic }
                            }
                            Behavior on y { NumberAnimation { duration: Commons.Style.duration(140); easing.type: Easing.OutCubic } }
                        }
                        LabelText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: quick.extent*.695 - app.y
                            width: parent.width - 6
                            horizontalAlignment: Text.AlignHCenter
                            color: app.highlighted ? "white" : root.fg
                            transform: Translate { y: 4*(1-app.arrival) }
                            text: app.modelData.title
                            font.weight: Font.Medium
                            font.pixelSize: card.narrow ? 12 : 14
                            style: Text.Raised; styleColor: root.alpha(root.deep,.74)
                        }
                        Rectangle {
                            anchors.right: icon.right; anchors.rightMargin: -9
                            y: icon.y - 5
                            width: 22; height: 22; radius: 8
                            opacity: root.hints ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: Commons.Style.duration(70) } }
                            color: root.accent
                            LabelText {
                                anchors.centerIn: parent
                                text: app.index + 1; color: root.deep; font.weight: Font.Bold
                            }
                        }
                        MouseArea {
                            Accessible.role: Accessible.Button
                            Accessible.name: app.modelData.title
                            Accessible.onPressAction: if (root.opened && root.homeView) root.activate(app.modelData)
                            id: hit; anchors.fill: parent; hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onPositionChanged: {
                                root.favoriteIndex = -1
                                root.hoverIndex = app.index
                            }
                            onEntered: root.hoverIndex = app.index
                            onExited: if (root.hoverIndex === app.index) root.hoverIndex = -1
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton) root.togglePin(app.modelData.value)
                                else root.activate(app.modelData)
                            }
                        }
                    }
                }
            }
            ListView {
                id: resultsList
                visible: !root.homeView
                x: card.gutter - 9; width: card.width - 2*x
                y: bar.height + 10
                height: Math.max(1, card.height - y - 10)
                opacity: Math.max(0, 1 - 2*card.homeMix)
                clip: true
                currentIndex: 0
                highlight: Rectangle {
                    radius: 15
                    gradient: Gradient {
                        GradientStop { position: 0; color: root.alpha(root.rim,.19) }
                        GradientStop { position: .52; color: root.alpha(root.rim,.105) }
                        GradientStop { position: 1; color: root.alpha(root.accent,.135) }
                    }
                    border.color: root.alpha(root.rim,.29)
                    Rectangle {
                        x: 5; width: 2.5; height: 16; radius: 1.25
                        anchors.verticalCenter: parent.verticalCenter
                        color: root.flash
                    }
                }
                highlightMoveDuration: Commons.Style.duration(74)
                highlightResizeDuration: 0
                cacheBuffer: 0
                LabelText {
                    anchors.centerIn: parent
                    visible: !root.rows.length
                    text: root.timeMode ? "No matching cities" : root.tab === 2 || root.query.startsWith("@") ? "No matching windows"
                        : root.tab === 1 ? "No matching apps" : root.tab === 4 ? "No matching tools" : "No matching settings"
                    color: root.quiet
                }
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar {
                    policy: resultsList.contentHeight > resultsList.height + 1 ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
                    interactive: false; width: 3; padding: 0; minimumSize: .08
                    contentItem: Rectangle { radius: 2; color: root.alpha(root.accent, .55) }
                }
                delegate: Item {
                    id: entry
                    visible: y < resultsList.contentY + resultsList.height && y + height > resultsList.contentY
                    required property int index
                    required property var modelData
                    readonly property bool chosen: ListView.isCurrentItem
                    readonly property bool isApp: modelData.action === "app"
                    readonly property bool copyable: modelData.action === "copy"
                    readonly property bool aligned: width > 560 && (root.timeMode || modelData.type === "HELP" || (root.tab === 4 && !root.query) || !!modelData.directory)
                    readonly property string shortcut: modelData.action === "prefix" ? String(modelData.key || modelData.value).trim() : ""
                    readonly property bool showKey: modelData.type !== "HELP" && width > 470 && shortcut.length > 0 && shortcut.length < 12
                    width: resultsList.width - (resultsList.contentHeight > resultsList.height + 1 ? 9 : 0)
                    height: root.rowHeight
                    readonly property color tint: entry.chosen ? root.accent : root.secondary
                    Rectangle {
                        anchors.fill: parent; anchors.margins: 1; radius: 14
                        color: !entry.chosen && pointer.containsMouse ? "#13ffffff" : "transparent"
                        border.width: 0
                        Behavior on color { ColorAnimation { duration: Commons.Style.duration(80) } }
                    }
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 11; anchors.rightMargin: 14
                        spacing: 12
                        Rectangle {
                            Layout.preferredWidth: 27; Layout.preferredHeight: 27
                            radius: 10
                            color: appIcon.visible ? "transparent" : entry.modelData.swatch || (entry.chosen ? root.alpha(root.flash,.145) : root.alpha(root.rim,.066))
                            border.width: entry.modelData.swatch || appIcon.visible ? 0 : 1
                            border.color: root.alpha(entry.chosen ? root.accent : root.rim,entry.chosen ? .36 : .12)
                            Behavior on color { enabled: !entry.modelData.swatch; ColorAnimation { duration: Commons.Style.duration(78) } }
                            Image {
                                id: appIcon
                                anchors.centerIn: parent
                                readonly property string iconName: entry.modelData.icon || (entry.isApp ? entry.modelData.value?.icon || "application-x-executable" : "")
                                width: 23; height: width
                                visible: status === Image.Ready
                                source: root.appIconUrl(entry.modelData.webIcon || iconName)
                                fillMode: Image.PreserveAspectFit
                                sourceSize: Qt.size(56,56)
                                asynchronous: true
                            }
                            Glyph {
                                id: symbol
                                anchors.centerIn: parent; width: 19; height: 19
                                name: entry.modelData.mark || ""; ink: entry.tint
                                visible: !appIcon.visible && !entry.modelData.swatch && !!paths[name]
                            }
                            LabelText {
                                anchors.centerIn: parent
                                visible: !appIcon.visible && !symbol.visible && !entry.modelData.swatch
                                text: entry.modelData.mark || "◇"
                                color: entry.tint
                                font.family: entry.modelData.iconFont || Qt.application.font.family
                                font.pixelSize: 16
                            }
                        }
                        LabelText {
                            text: entry.modelData.title
                            color: root.fg
                            font.pixelSize: entry.copyable && !root.timeMode ? 18 : 15
                            font.weight: entry.chosen ? Font.DemiBold : Font.Medium
                            Layout.maximumWidth: entry.aligned ? 165 : entry.width * (entry.width > 460 && entry.modelData.detail ? .55 : .74)
                            Layout.preferredWidth: entry.aligned ? 165 : implicitWidth
                            Layout.minimumWidth: 0
                        }
                        LabelText {
                            visible: root.timeMode && entry.copyable
                            text: visible ? entry.modelData.value : ""
                            font.pixelSize: 15; font.weight: Font.DemiBold
                            color: root.fg
                            Layout.preferredWidth: entry.width > 460 ? 112 : 88
                        }
                        LabelText {
                            Layout.fillWidth: true
                            visible: entry.width > 460
                            text: entry.modelData.detail || ""
                            color: entry.chosen ? root.fg : root.quiet; font.pixelSize: 13
                        }
                        Item { Layout.fillWidth: true; visible: entry.width <= 460 }
                        LabelText {
                            visible: entry.isApp && root.pins.includes(entry.modelData.value?.id)
                            text: "★"; color: root.accent
                        }
                        LabelText {
                            visible: entry.width > 500 && (entry.chosen || entry.showKey || (entry.modelData.action === "filter" && entry.modelData.value === root.tab))
                            text: entry.showKey ? entry.shortcut : entry.isApp ? (root.pins.includes(entry.modelData.value?.id) ? "Ctrl + P   Unpin" : "Ctrl + P   Pin") : root.actionLabel(entry.modelData)
                            font.pixelSize: 12
                            color: root.rim
                        }
                        Glyph {
                            visible: entry.width > 460 && (entry.showKey || entry.chosen || pointer.containsMouse) && entry.modelData.action !== "hint" && entry.modelData.action !== "filter"
                            opacity: entry.chosen || pointer.containsMouse ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: Commons.Style.duration(74) } }
                            implicitWidth: 16; implicitHeight: 16
                            ink: root.accent; name: "Arrow"
                        }
                    }
                    MouseArea {
                        Accessible.role: entry.modelData.action === "hint" ? Accessible.StaticText : Accessible.ListItem
                        Accessible.name: entry.modelData.title
                        Accessible.description: String(entry.modelData.detail || "")
                        Accessible.selected: entry.chosen
                        Accessible.onPressAction: {
                            if (!root.opened || root.resultsPending || entry.modelData.action === "hint") return
                            resultsList.currentIndex = entry.index
                            root.activate(entry.modelData)
                        }
                        id: pointer; anchors.fill: parent; hoverEnabled: true
                        cursorShape: entry.modelData.action === "hint" ? Qt.ArrowCursor : Qt.PointingHandCursor
                        acceptedButtons: entry.isApp ? Qt.LeftButton | Qt.RightButton : Qt.LeftButton
                        onClicked: mouse => {
                            if (root.resultsPending) return
                            if (mouse.button === Qt.RightButton) { root.togglePin(entry.modelData.value); return }
                            resultsList.currentIndex = entry.index
                            root.activate(entry.modelData)
                        }
                    }
                }
            }

            Rectangle {
                id: toast
                visible: !!notice.text
                x: clear.x - width - 10
                anchors.verticalCenter: bar.verticalCenter
                width: notice.implicitWidth + 32; height: 29
                color: root.alpha(root.bg,.95); radius: 15
                LabelText { id: notice; anchors.centerIn: parent; font.pixelSize: 13 }
            }
        }
    }
}
