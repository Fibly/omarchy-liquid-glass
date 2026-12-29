// Original contour studies. Interpolate pairs of cubic splines into folds of
// coloured thread. The same paths drive the previews and the desktop.
const studies = [
  { name: "Iris", sky: ["#171026","#332157","#100c27"],
    dyes: ["#0e0c20","#292057","#5042a4","#7768e9","#b490ff","#fbc9ff","#ffe7ea","#ed7ea2","#732880"] },
  { name: "Tide", sky: ["#022634","#09394e","#110f2e"],
    dyes: ["#081529","#0f3153","#105282","#218da5","#36d1b3","#b6ffe2","#fff5dd","#689def","#234677"] },
  { name: "Dawn", sky: ["#fffdf4","#ffceb8","#b695db"],
    dyes: ["#95546b","#cf8099","#ffaf95","#ffc484","#ffd4b4","#fff4da","#fffef7","#dda7f1","#be83cb"] }
];
function paint(canvas, index) {
  const { dyes, sky } = studies[index];
  const ctx = canvas.getContext("2d", { alpha: false, willReadFrequently: true });
  const w = canvas.width, h = canvas.height;
  const palette = dyes.map(v => [1,3,5].map(i => parseInt(v.slice(i,i+2),16)));
  const base = ctx.createLinearGradient(0,0,w,h);
  sky.forEach((color,i) => base.addColorStop(i/2,color));
  ctx.fillStyle = base;
  ctx.fillRect(0,0,w,h);
  ctx.save();
  ctx.scale(w/1600,h/720);
  if (index === 1) { ctx.translate(1600,0); ctx.scale(-1,1); }
  const rgb = (v) => "rgb(" + v.map(Math.round).join(",") + ")";
  const mix = (a,b,t) => a.map((v,i) => v+(b[i]-v)*t);
  function fold(start, end, stops, width) {
    const steps = Math.max(112,Math.floor(w * width));
    let next = 1;
    for (let j=0; j<=steps; j++) {
      const u = j / steps;
      while (stops[next][0] < u) next++;
      const [a, ca] = stops[next-1], [b, cb] = stops[next];
      const c = (u-a)/(b-a);
      const colour = mix(palette[ca],palette[cb],c*c*(3-2*c));
      const p = mix(start,end,u);
      const tilt = Math.sin(u*Math.PI) * (index === 2 ? -35 : 65);
      ctx.beginPath();
      ctx.moveTo(p[0],p[1]);
      for (let k=2; k<p.length; k+=6)
        ctx.bezierCurveTo(p[k]+tilt,p[k+1],p[k+2],p[k+3]-tilt,p[k+4],p[k+5]);
      ctx.lineWidth = Math.max(3.6, 1450 / steps);
      ctx.strokeStyle = rgb(colour);
      ctx.stroke();
      if (j===steps || j===0) {
        ctx.strokeStyle = "rgba(255,247,255,.55)";
        ctx.lineWidth = 1.15;
        ctx.stroke();
      }
    }
    ctx.lineWidth = 1;
    for (let i=0;i<105;i++) {
      const u = (i+.25)/105, p=mix(start,end,u);
      const tilt=Math.sin(u*Math.PI)*(index === 2 ? -35 : 65);
      ctx.beginPath();
      ctx.moveTo(p[0],p[1]);
      for (let k=2; k<p.length; k+=6)
        ctx.bezierCurveTo(p[k]+tilt,p[k+1],p[k+2],p[k+3]-tilt,p[k+4],p[k+5]);
      ctx.strokeStyle = i%7 ? "rgba(255,245,255,.075)" : "rgba(255,245,255,.17)";
      ctx.stroke();
    }
  }
  fold([-40,320, 410,220, 460,540, 880,355, 1170,227, 1200,-70, 1630,-160],
       [-40,580, 430,280, 610,720, 1140,410, 1410,252, 1360,155, 1630,80],
       [[0,2],[.12,4],[.19,5],[.26,3],[.58,2],[1,0]],.21);
  fold([-40,740, 310,680, 330,275, 660,280, 1150,288, 1010,690, 1640,620],
       [-40,148, 230,850, 750,325, 960,183, 1200,21, 1380,38, 1640,370],
       [[0,0],[.24,3],[.38,4],[.52,1],[.74,0],[.91,2],[.987,5],[1,6]],.35);
  fold([-40,330, 410,180, 570,820, 1140,510, 1420,358, 1430,270, 1640,285],
       [-40,830, 390,810, 880,890, 1200,830, 1510,772, 1540,562, 1640,565],
       [[0,6],[.035,4],[.1,3],[.25,2],[.58,1],[.86,0],[1,1]],.31);
  fold([-40,470, 240,710, 310,10, 705,358, 1010,627, 1160,638, 1640,285],
       [-40,650, 120,910, 250,170, 630,560, 955,894, 1190,850, 1640,705],
       [[0,8],[.09,7],[.16,5],[.185,6],[.255,4],[.41,3],[.72,1],[1,0]],.23);
  fold([-40,160, 310,245, 315,746, 725,695, 1110,647, 1230,365, 1640,510],
       [-40,-235, 230,905, 455,973, 790,905, 1140,834, 1320,698, 1640,985],
       [[0,5],[.055,4],[.16,3],[.29,1],[.5,0],[.82,1],[1,2]],.31);
  ctx.restore();
  // Soft falloff, then a deterministic fine grain to break up long ramps.
  const shade=ctx.createRadialGradient(w*.55,h*.41,0,w*.55,h*.41,w*.63);
  shade.addColorStop(0,"rgba(0,0,0,0)");
  shade.addColorStop(1,index===2?"rgba(100,30,90,.09)":"rgba(5,3,22,.48)");
  ctx.fillStyle=shade;
  ctx.fillRect(0,0,w,h);
  if (w>300) {
    let seed=7391;
    const pixels=ctx.getImageData(0,0,w,h);
    for(let i=0;i<pixels.data.length;i+=4) {
      seed=(seed*1664525+1013904223)>>>0;
      const grain=(seed/4294967296-.5)*8;
      for(let k=0;k<3;k++) pixels.data[i+k]+=grain;
    }
    ctx.putImageData(pixels,0,0);
  }
}
