function pct(x) { return Math.max(0,Math.min(1,x)) }
// Do not add guest times a second time. Linux includes them in user and nice.
function cpu(text) {
  const v=text.split("\n",1)[0].trim().split(/\s+/).slice(1,9).map(Number)
  if(v.length<5 || !v.every(Number.isFinite))return null
  return {all:v.reduce((a,b)=>a+b,0),idle:v[3]+v[4],threads:(text.match(/^cpu\d+\s/gm)||[]).length}
}
function load(a,b) {
  if(!a || !b || b.all<=a.all || b.idle<a.idle)return null
  return pct(1-(b.idle-a.idle)/(b.all-a.all))
}
function memory(text) {
  const total=Number(text.match(/^MemTotal:\s+(\d+)/m)?.[1])
  const free=Number(text.match(/^MemAvailable:\s+(\d+)/m)?.[1])
  if(!(total>0 && free>=0 && free<=total))return null
  return {used:(total-free)*1024,total:total*1024}
}
function disk(text) {
  const space=text.trim().split("\n").pop().trim().split(/\s+/).map(Number)
  if(!space || !(space[0]>0 && space[1]>=0))return null
  return {used:space[1],total:space[0]}
}
function network(text,time) {
  let down=0,up=0
  for(let line of text.split("\n")){
    const parts=line.trim().split(":")
    if(parts.length!==2 || !/^(en|wl|ww|eth|usb|wlan|rmnet|bond)/.test(parts[0]))continue
    const values=parts[1].trim().split(/\s+/)
    down+=Number(values[0])||0
    up+=Number(values[8])||0
  }
  return {down,up,time}
}
if (typeof module!=="undefined")module.exports={cpu,load,memory,disk,network}
