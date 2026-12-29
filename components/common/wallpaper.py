"""Small, local two-light palette for the command palette and Omarchy glass."""
from math import atan2, cos, degrees, hypot, radians, sin
from pathlib import Path
import fcntl
import json
import os
import subprocess
import sys

WIDTH, HEIGHT = 156, 104


def sample(path):
    if path.suffix.lower() in {".mp4", ".mkv", ".webm", ".mov", ".m4v", ".avi"}:
        # Pick a representative frame, not a black or transitional first frame.
        cmd = ["ffmpeg", "-loglevel", "error", "-nostdin", "-protocol_whitelist", "file",
               "-threads", "2", "-i", str(path), "-frames:v", "1",
               "-vf", f"scale={WIDTH}:{HEIGHT}:force_original_aspect_ratio=increase,crop={WIDTH}:{HEIGHT},thumbnail=24", "-pix_fmt", "rgb24",
               "-f", "rawvideo", "-"]
    else:
        cmd = ["magick", "-limit", "thread", "2", "-define", "jpeg:size=480x320",
               str(path)+"[0]", "-auto-orient", "-thumbnail", f"{WIDTH}x{HEIGHT}^",
               "-gravity", "center", "-extent", f"{WIDTH}x{HEIGHT}", "-colorspace", "sRGB", "-background", "black", "-alpha", "remove",
               "-depth", "8", "rgb:-"]
    data = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                          timeout=12, check=True).stdout
    if len(data) != WIDTH*HEIGHT*3:
        raise ValueError("Missing RGB samples")
    return list(zip(data[::3], data[1::3], data[2::3]))


def clamp(x, lo=0., hi=1.):
    return min(hi, max(lo, x))


def linear(x):
    return x/12.92 if x <= .04045 else ((x + .055)/1.055)**2.4


LINEAR = tuple(linear(i/255) for i in range(256))


def lab(rgb):
    r, g, b = (LINEAR[v] for v in rgb)
    l = (.4122214708*r + .5363325363*g + .0514459929*b)**(1/3)
    m = (.2119034982*r + .6806995451*g + .1073969566*b)**(1/3)
    s = (.0883024619*r + .2817188376*g + .6299787005*b)**(1/3)
    return (.2104542553*l + .793617785*m - .0040720468*s,
            1.9779984951*l - 2.428592205*m + .4505937099*s,
            .0259040371*l + .7827717662*m - .808675766*s)


def srgb(light, chroma, hue):
    """Reduce chroma at constant OKLCh lightness and hue until it fits sRGB."""
    x, y = cos(radians(hue)), sin(radians(hue))
    low, high = 0., chroma
    for _ in range(12):
        a, b = x*chroma, y*chroma
        l = (light + .3963377774*a + .2158037573*b)**3
        m = (light - .1055613458*a - .0638541728*b)**3
        s = (light - .0894841775*a - 1.291485548*b)**3
        rgb = (4.0767416621*l - 3.3077115913*m + .2309699292*s,
               -1.2684380046*l + 2.6097574011*m - .3413193965*s,
               -.0041960863*l - .7034186147*m + 1.707614701*s)
        if min(rgb) >= 0 and max(rgb) <= 1:
            if chroma == high:
                break
            low = chroma
        else:
            high = chroma
        chroma = (low + high)/2
    return "#" + "".join(f"{round(255*clamp(12.92*c if c<=.0031308 else 1.055*c**(1/2.4)-.055)):02x}"
                         for c in rgb)


def distance(h1, h2):
    return abs((h1-h2+180) % 360 - 180)


def lights(points, width, height):
    # Separate the colour of the glass (area) from the light catching
    # the rim (chroma). This stops a small red detail painting silver art red.
    # Each pixel votes into overlapping OKLCh hue ranges around the circle.
    field = [[0.]*4 for _ in range(36)]
    highlights = [[0.]*4 for _ in range(36)]
    for i, (light, a, b) in enumerate(points):
        c = hypot(a,b)
        if c < .009 or light < .10:
            continue
        hue = degrees(atan2(b,a))/10
        x, y = i%width, i//width
        interior = 1 - .15*((2*x/width-1)**2 + (2*y/height-1)**2)
        area = clamp((c-.008)/.018)**.66 * clamp((light-.07)/.21) * interior
        area *= .86 + .46*clamp(c/.10)
        sparkle = (max(0.,c-.021)*10)**2.1 * clamp((light-.10)/.54)**1.35 * interior
        k = round(hue)
        for j in range(k-3,k+4):
            t = (j-hue)**2
            m = max(0.,1.-t/12.25)**2
            weight = area*m
            g = field[j%36]
            g[0] += weight
            g[1] += weight*a
            g[2] += weight*b
            g[3] += weight*light
            if sparkle > 0 and t < 5.76:
                m = (1.-t/5.76)**2
                g = highlights[j%36]
                g[0] += m
                g[1] += m*sparkle*a
                g[2] += m*sparkle*b
                g[3] += m*sparkle

    n, a, b, light = max(field)
    coverage = n/len(points)
    if coverage < .012:
        hue, chroma = 260., .0
    else:
        hue = degrees(atan2(b,a))%360
        chroma = hypot(a,b)/n
    vivid = []
    for mass, a, b, weight in highlights:
        if mass < max(5,len(points)*.00085) or not weight:
            continue
        h = degrees(atan2(b,a))%360
        c = hypot(a,b)/weight
        score = weight/(mass+16)**.61
        vivid.append((score,h,c,mass))
    peak, flash, strength, _ = max(vivid,default=(0.,hue,chroma,0.))
    # On a colourful scene, allow a real, contrasting region to light
    # the opposite edge. A few stray pixels cannot earn a second colour.
    different = [t for t in vivid if distance(t[1],hue) > 34 and t[0] > .065*peak and t[3] > len(points)*.004]
    if different and distance(hue,flash) < 34:
        _, reflected, reflected_c, _ = max(different,key=lambda v:v[0]*min(1,distance(v[1],hue)/65))
        if distance(hue,reflected) > 65 and reflected_c >= .070 and chroma < .063 and coverage > .14:
            flash, strength = reflected, reflected_c
    else:
        reflected, reflected_c = flash, strength
    return hue,chroma,coverage,flash,strength,reflected,reflected_c


def palette(pixels, width=WIDTH, height=HEIGHT):
    if not pixels or len(pixels) != width*height:
        raise ValueError("Incomplete image")
    points = [lab(p) for p in pixels]
    h,c,area,flash,detail,reflected,rc = lights(points, width, height)
    avg = sum(p[0] for p in points)/len(points)
    # Lift a muted image without turning its shadows into neon. The two
    # bright colours have separate jobs: a vivid glint and legible text.
    body = clamp(c*1.67+.012,.027,.22)*clamp(area/.29,.31,1)
    vivid = clamp(.036+detail*1.62,.039,.245)
    if not c and not detail:
        body, vivid = .017,.025
        rc = .018
    # Hue-preserving lightness for saturated greens/cyans and reds/blues.
    def light(angle):
        return .68 + .134*max(0.,cos(radians(angle-139))) - .027*max(0.,cos(radians(angle-25)))
    # Local lightness lets a dark piece of the bar stay clear even if the
    # other end is over snow. Use a high percentile to ignore isolated dots.
    def light_at(x):
        vals = sorted(p[0] for i,p in enumerate(points[:width*max(1,height//16)])
                      if abs((i%width+.5)/width-x) <= .13)
        return round(vals[int(.9*len(vals))] if vals else avg,3)
    return dict(base=srgb(.168+avg*.078,clamp(body*.255,.007,.043),h),
                deep=srgb(.133+avg*.043,clamp(body*.195,.006,.032),h),
                rim=srgb(.947,clamp(body*.245,.008,.026),h), text=srgb(.987,.004,h),
                glow=srgb(light(h),body,h),
                flash=srgb(light(flash),vivid,flash),
                accent=srgb(.816,min(.16,vivid*.81),flash),
                reflection=srgb(light(reflected)+.052,clamp(rc*1.38+.013,.025,.185),reflected),
                strip=[light_at(x) for x in (.11,.5,.89)])


def signature(path):
    s = path.stat()
    return '-'.join(str(n) for n in (Path(__file__).stat().st_mtime_ns, s.st_dev,
                                      s.st_ino, s.st_size, s.st_mtime_ns, s.st_ctime_ns))


def detect(link):
    path = link.resolve(strict=True)
    if not path.is_file():
        raise ValueError("Wallpaper unavailable")
    key = signature(path)
    cache = None
    entries = {}
    runtime = os.getenv("XDG_RUNTIME_DIR")
    if runtime:
        try:
            # Session RAM only. No images or filenames. Two consumers starting
            # together share one decode and the last 24 palettes.
            cache = (Path(runtime)/"omarchy-glass-colors.json").open("a+")
            fcntl.flock(cache, fcntl.LOCK_EX)
            cache.seek(0)
            entries = json.load(cache)
            if not isinstance(entries, dict):
                entries = {}
        except ValueError:
            entries = {}
        except OSError:
            if cache:
                cache.close()
            cache = None
    try:
        if signature(link) != key:
            return {"stale": True}
        result = entries.get(key) if cache else None
        if not isinstance(result,dict) or not result.get("reflection"):
            result = palette(sample(path))
            if cache:
                entries = dict(list(entries.items())[-23:])
                entries[key] = result
                try:
                    cache.seek(0)
                    cache.truncate()
                    json.dump(entries, cache, separators=(',',':'))
                    cache.flush()
                except OSError:
                    pass
        if signature(link) != key:
            return {"stale": True}
        # Publish only the current wallpaper's colours. Popups and notifications
        # watch this small file instead of running their own image decoders.
        state = Path(os.getenv("XDG_STATE_HOME") or Path.home()/".local/state")
        if runtime and cache and link == state/"omarchy/current/background":
            active = Path(runtime)/"omarchy-glass-active.json"
            payload = json.dumps(result, separators=(',',':'))
            try:
                if not active.exists() or active.read_text() != payload:
                    tmp = active.with_suffix(".new")
                    tmp.write_text(payload)
                    tmp.replace(active)
            except OSError:
                pass
        return result
    finally:
        if cache:
            cache.close()


if __name__ == "__main__":
    try:
        print(json.dumps(detect(Path(sys.argv[1])) if len(sys.argv)==2 else None))
    except (OSError, ValueError, subprocess.SubprocessError):
        print("null")
