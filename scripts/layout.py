"""Merge Glass plugins into Omarchy's shell.json without replacing the desktop."""
from copy import deepcopy

PLUGINS = {
    "bar": "bar", "controls": "indicators", "resources": "resources",
    "workspaces": "workspaces", "media": "media-preview", "menu": "menu",
    "picker": "image-picker", "transitions": "background", "osd": "osd",
    "notifications": "notifications", "proton-pass": "proton-pass", "sidecast": "sidecast",
    "lock": "lock",
}
MAIN = ("left", "centerBegin", "center", "centerEnd", "right")
SECTIONS = (*MAIN, "tray")
CONTROLS = ("Tailscale", "StayAwake", "Dnd", "NightLight", "Reminder",
            "RemoteSession", "ScreenRecording", "PasswordlessLogin", "PasswordlessSudo")
REPLACEMENTS = {"workspaces", "controls", "menu"}
SERVICES = {"menu", "picker", "transitions", "osd", "notifications", "lock"}
WIDGETS = {"resources": "right", "media": "right", "proton-pass": "tray", "sidecast": "tray"}
COLOR_READERS = {"menu", "workspaces", "notifications", "osd", "transitions", "resources", "media", "sidecast"}
COLOR_SERVICE = "fibly.palette"


def needs_sampler(parts):
    return "bar" not in parts and bool(COLOR_READERS & parts)


def ident(entry):
    return entry if isinstance(entry, str) else entry["id"]


def validate(config):
    """Reject malformed structures before interpreting or normalizing them."""
    def item(entry):
        name = entry.get("id") if isinstance(entry, dict) else entry
        return isinstance(name, str) and bool(name.strip())

    def entries(values, field, strings=False):
        if not isinstance(values, list) or not all(
            item(value) and (not strings or isinstance(value, str)) for value in values
        ):
            raise ValueError(f"Expected a list of valid entries in shell.json at {field}.")

    if (not isinstance(config, dict) or type(config.get("version")) is not int
            or config["version"] != 1):
        raise ValueError("Expected Omarchy shell.json version 1. No changes written.")
    for key in ("plugins", "disabledPlugins", "cloneSourceRestores"):
        entries(config.get(key, []), key, strings=key != "plugins")
    bar = config.get("bar", {})
    if not isinstance(bar, dict) or not isinstance(bar.get("layout", {}), dict):
        raise ValueError("Expected a bar and layout object in shell.json.")
    for key in SECTIONS:
        widgets = bar.get("layout", {}).get(key, [])
        entries(widgets, "bar.layout." + key)
        for entry in widgets:
            if isinstance(entry, dict) and entry["id"] in ("omarchy.indicators", "fibly.indicators"):
                for field in ("items", "indicators"):
                    if field in entry:
                        entries(entry[field], "bar.layout." + key + "." + field)
    removed = bar.get("removedWidgets", [])
    if not isinstance(removed, list) or not all(
        isinstance(record, dict) and item(record.get("entry")) for record in removed
    ):
        raise ValueError("Expected a list of saved widgets in shell.json at bar.removedWidgets.")
    for record in removed:
        entries(record.get("members", []), "bar.removedWidgets.members", strings=True)
    return config


def widget(name):
    return "fibly." + PLUGINS[name]


def original(name):
    return "omarchy." + PLUGINS[name]


def location(layout, key):
    return next(((s, i) for s in SECTIONS for i, entry in enumerate(layout.get(s, []))
                 if ident(entry) == key), None)


def preferred(parts, prior=None):
    """A fresh, hardware-independent layout. Only used on explicit request."""
    def item(part):
        return widget(part) if part in parts else original(part)

    groups = {
        "left": [item("menu"), "omarchy.clock", "omarchy.elsewhen", "omarchy.weather", item("controls")],
        "centerBegin": [], "center": [item("workspaces")],
        "centerEnd": ["omarchy.system-update"],
        "right": ["omarchy.tray", "omarchy.camera", "omarchy.keyboard-layout", "omarchy.agents",
                  "omarchy.network", "omarchy.mv7plus", "omarchy.audio", "omarchy.power"],
        "tray": ["omarchy.bluetooth", "omarchy.monitor"],
    }
    def placement(name):
        # Reset placement, not weather locations, keyboard settings or cities.
        # A popout has new membership and cannot inherit single-item flags.
        if name not in (original("controls"), widget("controls")):
            point = location(prior or {}, name)
            if point:
                entry = prior[point[0]][point[1]]
                if isinstance(entry, dict):
                    copy = deepcopy(entry)
                    copy.pop("popout", None)
                    return copy
        return {"id": name}

    layout = {s: [placement(name) for name in group] for s, group in groups.items()}
    layout["left"][1].update(format="ddd d MMM h:mm AP", formatAlt="d MMMM 'W'ww yyyy",
                             verticalFormat="HH\n—\nmm")
    # These are Omarchy's first-run defaults. Seed them so the first shell
    # launch doesn't appear to be a user reordering the reference layout.
    world = layout["left"][2]
    if not any(k in world for k in ("cities", "zones")):
        world["cities"] = [{"name": name, "zone": zone} for name, zone in (
            ("Los Angeles", "America/Los_Angeles"), ("Paris", "Europe/Paris"), ("Tokyo", "Asia/Tokyo"))]
    return layout


def controls(layout):
    point = location(layout, widget("controls"))
    if not point:
        layout["left"].append({"id": widget("controls")})
        point = ("left", len(layout["left"]) - 1)
    section, index = point
    host = layout[section][index]
    if host.get("modular") or host.get("single"):
        return
    if section == "tray":
        layout["left"].append(layout["tray"].pop(index))
    keys = host.pop("items", None) or host.pop("indicators", None) or CONTROLS
    host["modular"] = True
    selected = {}
    for entry in keys:
        selected.setdefault(ident(entry), entry)
    for entry in selected.values():
        layout.setdefault("tray", []).append({
            "id": widget("controls"), "single": True, "items": [deepcopy(entry)],
            "alwaysShow": True, "popout": "controls",
        })


def release_popout(bar):
    """Other widgets moved into Controls still need a reachable home."""
    layout = bar["layout"]
    moved = False
    for entry in layout.get("tray", []):
        if isinstance(entry, dict) and entry.get("popout") == "controls":
            entry.pop("popout")
            moved = True
    if moved and not location(layout, "omarchy.tray"):
        saved = bar.get("removedWidgets", [])
        tray = next((r for r in saved if ident(r["entry"]) == "omarchy.tray"), None)
        if tray:
            saved.remove(tray)
        layout["right"].insert(0, tray["entry"] if tray else {"id": "omarchy.tray"})
    for record in bar.get("removedWidgets", []):
        if record.get("region") == "quick":
            record["region"] = "tray"
            record["index"] = -1


def restore_service(config, base, child, source):
    """Recover an explicitly configured built-in without disturbing new plugins."""
    set_items(config, "plugins", {child}, [])
    plugins = config.setdefault("plugins", [])
    originals = base.get("plugins", [])
    if not any(ident(p) == source for p in plugins):
        for i, entry in enumerate(originals):
            if ident(entry) == source:
                plugins.insert(i, deepcopy(entry))
                break
    if not plugins and "plugins" not in base:
        del config["plugins"]


def set_items(config, field, removals, additions):
    items = [e for e in config.get(field, []) if ident(e) not in removals]
    for item in additions:
        if not any(ident(item) == ident(e) for e in items):
            items.append(item)
    if items or field in config:
        config[field] = items


def change_widget(layout, old, new, base=None):
    """Keep the user's order, nested settings and string-form entries."""
    for section in SECTIONS:
        if section not in layout:
            continue
        dest = []
        for entry in layout[section]:
            if ident(entry) != old:
                dest.append(entry)
                continue
            if not new:
                continue
            if old == widget("controls"):
                if isinstance(entry, dict) and entry.get("single"):
                    continue
                # Recover an existing user's original per-indicator preferences.
                point = location(base, new) if base else None
                if point:
                    dest.append(deepcopy(base[point[0]][point[1]]))
                else:
                    dest.append({"id": new})
                continue
            dest.append({**(entry if isinstance(entry, dict) else {}), "id": new})
        layout[section] = dest


def enable_widgets(layout, added):
    for part in sorted(added & REPLACEMENTS):
        change_widget(layout, original(part), widget(part))
    if "controls" in added:
        controls(layout)
    if "workspaces" in added and not location(layout, widget("workspaces")):
        layout["left"].append({"id": widget("workspaces")})
    for part, where in WIDGETS.items():
        if part not in added or location(layout, widget(part)):
            continue
        before = None
        if part == "resources":
            before = location(layout, "omarchy.power")
        elif part == "media":
            before = location(layout, "omarchy.tray")
        elif where == "tray" and not location(layout, "omarchy.tray"):
            layout["right"].insert(0, {"id": "omarchy.tray"})
        if part == "proton-pass":
            before = location(layout, "omarchy.monitor")
        section, i = before or (where, len(layout.get(where, [])))
        layout.setdefault(section, []).insert(i, {"id": widget(part)})


def merge(current, base, previous, was, parts, fresh=False, touched=()):
    """Restore pristine fields exactly, or merge just our IDs into live edits."""
    config = deepcopy(current)
    was, parts = set(was) & PLUGINS.keys(), set(parts) & PLUGINS.keys()
    added, removed = parts - was, was - parts
    if "lock" in added and original("lock") in config.get("disabledPlugins", []):
        raise ValueError("The built-in lock is already disabled. Keep your existing lock setup or restore Omarchy's lock before selecting lock.")
    if needs_sampler(parts):
        set_items(config, "plugins", set(), [{"id": COLOR_SERVICE}])
    elif needs_sampler(was):
        set_items(config, "plugins", {COLOR_SERVICE}, [])
    if not (added or removed or fresh):
        return config

    was_disabled = set(base.get("disabledPlugins", []))
    for part in sorted(removed & SERVICES):
        child, source = widget(part), original(part)
        restore_service(config, base, child, source)
        if source not in was_disabled:
            set_items(config, "disabledPlugins", {source}, [])
        if child in was_disabled:
            set_items(config, "disabledPlugins", set(), [child])
        set_items(config, "cloneSourceRestores", {child}, [])
    for part in sorted(added & SERVICES):
        child, source = widget(part), original(part)
        # A menu remains reachable even if its optional button is in the drawer.
        previous_source = next((e for e in config.get("plugins", []) if ident(e) == source), {})
        settings = previous_source if isinstance(previous_source, dict) else {}
        set_items(config, "plugins", {source}, [{**settings, "id": child}])
        set_items(config, "disabledPlugins", {child}, [source])
        if source not in was_disabled:
            set_items(config, "cloneSourceRestores", set(), [child])

    if (added | removed) & (REPLACEMENTS | WIDGETS.keys() | {"bar"}) or fresh:
        bar = config.setdefault("bar", {})
        layout = bar.setdefault("layout", {})
        original_bar = base.get("bar", {})
        old_bar = previous.get("bar", {})
        if "bar" in added or fresh:
            bar.update(id=widget("bar"), background="glassy")
        if fresh:
            bar.update(position="top", layout=preferred(parts, layout))
            layout = bar["layout"]
            bar.pop("removedWidgets", None)
        if "bar" in removed:
            for field in ("id", "background", "position"):
                if ((field not in touched and bar.get(field) == old_bar.get(field))
                        or (field == "id" and bar.get("id") == widget("bar"))):
                    restore(bar, original_bar, field)
        for name in MAIN:
            layout.setdefault(name, [])
        for part in sorted(removed & (REPLACEMENTS | WIDGETS.keys())):
            change_widget(layout, widget(part), original(part) if part in REPLACEMENTS else None,
                          original_bar.get("layout", {}))
        if removed and "removedWidgets" in bar:
            gone = {widget(p) for p in removed}
            bar["removedWidgets"] = [e for e in bar["removedWidgets"] if ident(e["entry"]) not in gone]
            for record in bar["removedWidgets"]:
                if "members" in record:
                    record["members"] = [m for m in record["members"] if m not in gone]
        if "controls" in removed:
            release_popout(bar)
        enable_widgets(layout, parts if fresh else added)
        if not parts & (REPLACEMENTS | WIDGETS.keys() | {"bar"}):
            for field in ("layout", "removedWidgets"):
                if field not in touched and current.get("bar", {}).get(field) == old_bar.get(field):
                    restore(bar, original_bar, field)
            if not bar and "bar" not in base:
                config.pop("bar")
    if not parts & SERVICES and not needs_sampler(parts):
        for name in ("plugins", "disabledPlugins", "cloneSourceRestores"):
            if (name not in touched and current.get(name) == previous.get(name)) or (not config.get(name) and name not in base):
                restore(config, base, name)
    return config


def restore(dest, original, field):
    if field in original:
        dest[field] = deepcopy(original[field])
    else:
        dest.pop(field, None)
