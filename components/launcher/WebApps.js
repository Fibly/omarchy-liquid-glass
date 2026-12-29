// Service URLs, command aliases and secondary actions live here.
const youtubeBase = 'https://www.youtube.com/'
const twitchBase = 'https://www.twitch.tv/'
const driveBase = 'https://drive.google.com/drive/'
const mailBase = 'https://mail.google.com/mail/'
const calendarBase = 'https://calendar.google.com/calendar/'
const encode = encodeURIComponent
const youtubeSearch = query => youtubeBase + 'results?search_query=' + encode(query)
const twitchSearch = query => twitchBase + 'search?term=' + encode(query)
const driveSearch = query => driveBase + 'search?q=' + encode(query)
const youtubeHandle = /^@[^\s/@?#]+$/u
const twitchHandle = /^@?[a-z0-9_]{1,25}$/i

function link(title, detail, url) { return {title, detail, url} }
function prompt(title, prefix, example, url) { return {title, prefix, example, url} }

const sites = [
    {
        name: 'YouTube', icon: 'youtube', mark: '▶', aliases: ['youtube', 'yt'], home: youtubeBase,
        search: prompt('Search YouTube', 'search', 'Try a video title or topic', youtubeSearch),
        actions: [
            link('YouTube Subscriptions', 'Videos from channels you follow', youtubeBase + 'feed/subscriptions'),
            prompt('Find a YouTube channel', 'channel', 'Enter a channel name or @handle', query =>
                youtubeHandle.test(query) ? youtubeBase + '@' + encode(query.slice(1)) : youtubeSearch(query) + '&sp=EgIQAg%253D%253D'),
            link('YouTube Watch Later', 'Open your Watch Later playlist', youtubeBase + 'playlist?list=WL')
        ],
        quick: query => youtubeHandle.test(query) ? youtubeBase + '@' + encode(query.slice(1)) : ''
    },
    {
        name: 'Twitch', icon: 'twitch', mark: '◉', aliases: ['twitch'], home: twitchBase,
        search: prompt('Search Twitch', 'search', 'Try a streamer, game, or stream title', twitchSearch),
        actions: [
            link('Twitch Following', 'Streams and channels you follow', twitchBase + 'directory/following'),
            prompt('Find a Twitch channel', 'channel', 'Enter a username or search by display name', query =>
                twitchHandle.test(query) ? twitchBase + encode(query.replace(/^@/, '')) : twitchSearch(query)),
            link('Twitch Browse', 'Browse live categories', twitchBase + 'directory')
        ],
        quick: query => query.startsWith('@') && twitchHandle.test(query) ? twitchBase + encode(query.slice(1)) : ''
    },
    {
        name: 'Google Drive', icon: 'google-drive', mark: '△', aliases: ['google drive', 'drive'], home: driveBase + 'my-drive',
        search: prompt('Search Google Drive', 'search', 'Try a file name, phrase, or Drive filter', driveSearch),
        actions: [link('Google Drive Shared with me', 'Open files shared with you', driveBase + 'shared-with-me'),
            link('Google Drive Recent', 'Open recently accessed files', driveBase + 'recent')]
    },
    {
        name: 'Google Docs', icon: 'google-docs', mark: '▤', aliases: ['google docs', 'docs'], home: 'https://docs.google.com/document/',
        search: prompt('Search documents', 'search', 'Enter a title or phrase', query => driveSearch('type:document ' + query)),
        actions: []
    },
    {
        name: 'Google Sheets', icon: 'google-sheets', mark: '▦', aliases: ['google sheets', 'sheets'], home: 'https://docs.google.com/spreadsheets/',
        search: prompt('Search spreadsheets', 'search', 'Enter a title or phrase', query => driveSearch('type:spreadsheet ' + query)),
        actions: []
    },
    {
        name: 'Gmail', icon: 'gmail', mark: '✉', aliases: ['gmail'], home: mailBase,
        search: prompt('Search Gmail', 'search', 'Try a subject, sender, or Gmail filter', query => mailBase + '#search/' + encode(query)),
        actions: [link('Gmail Starred', 'Open starred messages', mailBase + '#starred')]
    },
    {
        name: 'Google Calendar', icon: 'google-calendar', mark: '▣', aliases: ['google calendar', 'calendar'], home: calendarBase,
        actions: [link('Google Calendar Today', 'Open today’s schedule', calendarBase + 'r/day')]
    }
]

function isBareAlias(input) {
    const normalized = input.trim().toLowerCase().replace(/\s+/g, ' ')
    return sites.some(site => site.aliases.includes(normalized))
}

function match(input) {
    const query = input.trim()
    const lower = query.toLowerCase().replace(/\s+/g, ' ')
    if (lower === 'web apps' || lower === 'webapps')
        return sites.map(site => ({site, title: site.name, detail: 'Browse web app actions', action: 'prefix', value: site.aliases[0] + ' '}))

    for (const site of sites) {
        const alias = site.aliases.find(name => lower === name || lower.startsWith(name + ' '))
        if (!alias) continue
        const service = new RegExp('^' + alias.replace(/ /g, '\\s+') + '(?:\\s+|$)', 'i').exec(query)
        const rest = query.slice(service[0].length).trim()
        const keyword = rest.toLowerCase().replace(/\s+/g, ' ')
        const open = (title, detail, value) => ({site, title, detail, action: 'webapp', value})
        const options = site.search ? [site.search].concat(site.actions) : site.actions
        const command = option => option.prefix
            ? {site, title: option.title, detail: alias + ' ' + option.prefix + ' …', action: 'prefix', value: alias + ' ' + option.prefix + ' '}
            : open(option.title, option.detail, option.url)
        if (!rest) return [open('Open ' + site.name, 'Web app', site.home)].concat(options.map(command))

        // Match fixed destinations by their displayed names, without the site prefix.
        const destinations = site.actions.filter(a => !a.prefix && a.title.toLowerCase().startsWith(site.name.toLowerCase() + ' '))
        const direct = destinations.find(a => a.title.slice(site.name.length + 1).toLowerCase() === keyword)
        if (direct) return [command(direct)]
        const typed = options.find(a => a.prefix && (keyword === a.prefix || keyword.startsWith(a.prefix + ' ')))
        if (typed) {
            const terms = rest.slice(typed.prefix.length).trim()
            return terms ? [open(typed.title, terms, typed.url(terms))]
                : [{site, title: typed.title, detail: typed.example, action: 'hint', value: null}]
        }
        const quick = site.quick && site.quick(rest)
        if (quick) return [open('Open ' + site.name + ' channel', rest, quick)]
        const suggested = options.filter(a => a.prefix ? a !== site.search && a.prefix.startsWith(keyword)
            : destinations.includes(a) && a.title.slice(site.name.length + 1).toLowerCase().startsWith(keyword)).map(command)
        if (site.search) return suggested.concat(open(site.search.title, rest, site.search.url(rest)))
        return suggested.length ? suggested : [{site, title: 'No matching actions', detail: 'Try ' + alias + ' today', action: 'hint', value: null}]
    }
    return null
}
