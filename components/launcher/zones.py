"""Read local zoneinfo only when the launcher is showing the world clock."""
import json
import os
from datetime import datetime, timezone
from pathlib import Path
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

def read(path, default):
    try:
        return json.loads(path.read_text())
    except (OSError, ValueError):
        return default

def locations():
    config = Path(os.getenv("XDG_CONFIG_HOME") or Path.home() / ".config")
    shell = read(config / "omarchy/shell.json", {})
    for group in shell.get("bar", {}).get("layout", {}).values():
        if not isinstance(group, list):
            continue
        for widget in group:
            if isinstance(widget, dict) and widget.get("id") == "omarchy.elsewhen":
                for city in widget.get("cities", []):
                    if isinstance(city, dict) and city.get("name") and city.get("zone"):
                        yield city["name"], city["zone"]
    yield "UTC", "UTC"
    omarchy = Path(os.getenv("OMARCHY_PATH") or "/usr/share/omarchy")
    for city in read(omarchy / "shell/plugins/panels/elsewhen/cities.json", []):
        yield city[0], city[1]
    for line in Path("/usr/share/zoneinfo/zone.tab").read_text().splitlines():
        if line and not line.startswith("#"):
            zone = line.split("\t")[2]
            yield zone.split("/")[-1].replace("_", " "), zone

now = datetime.now(timezone.utc)
rows = []
for city, zone in dict.fromkeys(locations()):
    try:
        when = now.astimezone(ZoneInfo(zone))
    except (ValueError, ZoneInfoNotFoundError):
        continue
    rows.append([city, zone, when.strftime("%-I:%M %p"), when.strftime("%a, %b %-d · %Z")])
print(json.dumps(rows))
