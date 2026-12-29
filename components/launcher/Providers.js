// Arithmetic only. No JavaScript evaluation or subprocesses.
function calculate(source) {
    if (!source.trim() || source.length > 180) return null
    const text = source.replace(/×/g, '*').replace(/÷/g, '/').replace(/−/g, '-').replace(/\*\*/g, '^')
    let pos = 0
    function space() { while (/\s/.test(text.charAt(pos))) pos++ }
    function eat(token) {
        space()
        if (text.charAt(pos) !== token) return false
        pos++
        return true
    }
    function sum() {
        let n = product()
        while (true) {
            if (eat('+')) n += product()
            else if (eat('-')) n -= product()
            else return n
        }
    }
    function product() {
        let n = unary()
        while (true) {
            if (eat('*')) n *= unary()
            else if (eat('/')) n /= unary()
            else return n
        }
    }
    function unary() {
        if (eat('+')) return unary()
        if (eat('-')) return -unary()
        let n = atom()
        if (eat('%')) n /= 100
        return eat('^') ? Math.pow(n, unary()) : n
    }
    function atom() {
        if (eat('(')) {
            const n = sum()
            if (!eat(')')) throw Error('Missing )')
            return n
        }
        const match = text.slice(pos).match(/^(?:\d+(?:\.\d*)?|\.\d+)(?:e[+-]?\d+)?/i)
        if (!match) throw Error('Expected a number')
        pos += match[0].length
        return Number(match[0])
    }
    try {
        const value = sum()
        space()
        return pos === text.length && Number.isFinite(value) ? String(Number(value.toPrecision(14))) : null
    } catch (_) { return null }
}

function colors(text) {
    const values = {}
    for (const line of text.split('\n')) {
        const match = line.match(/^\s*([a-z_]+)\s*=\s*["'](#[0-9a-fA-F]{6})["']\s*(?:#.*)?$/)
        if (match) values[match[1]] = match[2]
    }
    return values
}

function rank(needle, title, keywords) {
    return rankIndexed(needle, needle.split(/\s+/), title.toLowerCase(), (title + ' ' + keywords).toLowerCase())
}

function rankIndexed(needle, terms, name, haystack) {
    if (!needle || name === needle) return 0
    if (name.startsWith(needle)) return 1
    if (name.includes(needle)) return 2
    if (terms.every(word => haystack.includes(word))) return 3
    // Abbreviations like "vsc" or "chgp". Keep short, noisy matches out.
    if (needle.length < 3 || /\s/.test(needle) || name[0] !== needle[0]) return -1
    let pos = 0
    for (const ch of needle) {
        pos = name.indexOf(ch, pos)
        if (pos < 0) return -1
        pos++
    }
    return 4 + (pos - needle.length) / Math.max(1, name.length)
}

// A host takes precedence over fuzzy matches and web app aliases. Keep paths
// and query strings exactly as typed, including capitalization and escapes.
function address(query) {
    const text = query.trim()
    if (!text || /[\x00-\x1f\x7f\\]/.test(text)) return ""
    if (/^https?:\/\//i.test(text)) {
        if (!/^https?:\/\/[^\s/?#]+(?:[/?#].*)?$/i.test(text)) return ""
        try {
            if (!new URL(text).hostname) return ""
            return text.replace(/ /g, "%20")
        } catch (_) { return "" }
    }
    const parts = text.match(/^(\[[0-9a-f:.]+\]|[^\s:/?#@\\\[\]]+)(?::(\d{1,5}))?([/?#].*)?$/i)
    if (!parts || Number(parts[2]) > 65535) return ""
    const addressText = text.replace(/ /g, "%20")
    let host = parts[1].toLowerCase()
    const ipv6 = host.startsWith("[")
    // Qt's URL parser handles compressed IPv6, IDNA and international dots.
    // Avoid a URL parse for ordinary app names and ASCII hosts.
    if (ipv6 || /[^\x00-\x7f]/.test(host)) {
        try {
            const parsed = new URL("https://" + host)
            if (ipv6) {
                if (!parsed.hostname.includes(":")) return ""
                const local = parsed.hostname === "::1" || parsed.hostname === "[::1]"
                return (local ? "http://" : "https://") + addressText
            }
            host = String(parsed).slice(8).replace(/\/$/, "")
        } catch (_) { return "" }
    }
    if (host.endsWith(".")) host = host.slice(0,-1)
    if (!host || host.length > 253) return ""
    const ip = /^\d{1,3}(?:\.\d{1,3}){3}$/.test(host) &&
        host.split(".").every(n => Number(n) <= 255)
    const domain = /^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+(?:[a-z]{2,63}|xn--[a-z0-9-]{1,58}[a-z0-9])$/.test(host)
    if (!domain && !ip && host !== "localhost") return ""
    const loopback = host === "localhost" || host.endsWith(".localhost") || (ip && host.startsWith("127."))
    return (loopback ? "http://" : "https://") + addressText
}

// Linear factors are relative to the first unit in each group.
const groups = [
    {m:1, km:1000, cm:.01, mm:.001, ft:.3048, in:.0254, yd:.9144, mi:1609.344},
    {kg:1, g:.001, mg:.000001, lb:.45359237, oz:.028349523125},
    {s:1, ms:.001, min:60, h:3600, day:86400, wk:604800},
    {l:1, ml:.001, gal:3.785411784, cup:.2365882365, tbsp:.01478676478125, tsp:.00492892159375},
    {"m/s":1, "km/h":1/3.6, mph:.44704, kn:1852/3600},
    {b:1, kb:1e3, mb:1e6, gb:1e9, tb:1e12, kib:1024, mib:1048576, gib:1073741824, tib:1099511627776},
    {c:1, f:1, k:1}
]
const aliases = {
    meters:"m", meter:"m", miles:"mi", mile:"mi", feet:"ft", foot:"ft", inches:"in", inch:"in",
    lbs:"lb", pound:"lb", pounds:"lb", kgs:"kg", grams:"g", hours:"h", hour:"h", hr:"h", hrs:"h",
    minutes:"min", minute:"min", mins:"min", sec:"s", seconds:"s", days:"day", weeks:"wk",
    cups:"cup", liters:"l", gallons:"gal", kph:"km/h", kmh:"km/h", knots:"kn",
    celsius:"c", fahrenheit:"f", kelvin:"k", bytes:"b"
}
function unitLabel(u) {
    if (u === "c" || u === "f") return "°" + u.toUpperCase()
    if (u === "l" || u === "ml") return u.replace("l","L")
    if (/^[kmgt]?i?b$/.test(u) || u === "k") return u.toUpperCase().replace("I","i")
    return u
}
function convert(input) {
    const m = input.toLowerCase().match(/^([+\-−]?(?:\d+\.?\d*|\.\d+))\s*°?([a-z/]+)\s*(?:to|in|=|→)\s*°?([a-z/]+)$/)
    if (!m) return null
    const a = aliases[m[2]] || m[2], b = aliases[m[3]] || m[3]
    const group = groups.find(g => typeof g[a] === "number" && typeof g[b] === "number")
    if (!group) return null
    const n = Number(m[1].replace("−","-"))
    let v = n * group[a] / group[b]
    if ("c" in group && a !== b) {
        const c = a === "f" ? (n-32)*5/9 : a === "k" ? n-273.15 : n
        v = b === "f" ? c*9/5+32 : b === "k" ? c+273.15 : c
        if (Math.abs(v) < 1e-12) v = 0
    }
    if (!Number.isFinite(v)) return null
    return Number(v.toPrecision(10)) + " " + unitLabel(b)
}
function swatch(input) {
    if (!/^#(?:[0-9a-f]{3}|[0-9a-f]{6})$/i.test(input)) return null
    const hex = input.length === 4 ? input.slice(1).split("").map(x=>x+x).join("") : input.slice(1)
    const rgb = hex.match(/../g).map(x=>parseInt(x,16))
    const [r,g,b] = rgb.map(x=>x/255)
    const hi = Math.max(r,g,b), lo = Math.min(r,g,b), diff = hi-lo, l = (hi+lo)/2
    const s = diff ? diff/(1-Math.abs(2*l-1)) : 0
    const h = !diff ? 0 : hi === r ? (g-b)/diff : hi === g ? (b-r)/diff+2 : (r-g)/diff+4
    return ["rgb(" + rgb.join(", ") + ")", "hsl(" + (Math.round(h*60)+360)%360 + ", " + Math.round(s*100) + "%, " + Math.round(l*100) + "%)", "#"+hex.toUpperCase()]
}
