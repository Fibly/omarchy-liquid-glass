.pragma library

function label(value) {
  return String(value || "").slice(0, 512).replace(/[\u0000-\u001f\u007f-\u009f]+/g, " ").trim()
}

function activePlayer(players, stoppedState) {
  let paused = null
  for (const player of players) {
    if (!player || player.dbusName === "org.mpris.MediaPlayer2.playerctld") continue
    if (!label(player.trackTitle) && !label(player.trackArtist)) continue
    if (player.isPlaying) return player
    if (!paused && player.playbackState !== stoppedState) paused = player
  }
  return paused
}

function artworkUrl(value) {
  const url = String(value || "")
  // Local and embedded art can go directly to the image component.
  // Remote art is routed separately through the bounded cover helper.
  if (url.length <= 4096 && /^file:\/\/\/[^?#\r\n]+\.(avif|gif|jpe?g|png|webp)$/i.test(url)) return url
  if (url.length <= 512 * 1024 && /^data:image\/(avif|gif|jpeg|png|webp);base64,[A-Za-z0-9+/]+={0,2}$/i.test(url)) return url
  return ""
}

function position(value, duration) {
  return Number.isFinite(value) ? Math.max(0, Math.min(value, duration)) : 0
}
