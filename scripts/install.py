#!/usr/bin/env python3
"""Install selected Omarchy Liquid Glass components. Plans are read-only by default."""
import argparse
import json
import os
from pathlib import Path
import re
import shlex
import shutil
import subprocess
import sys
import tempfile

import folio
import lockscreen

from layout import (COLOR_READERS, COLOR_SERVICE, PLUGINS, REPLACEMENTS,
                    WIDGETS, merge, needs_sampler, validate, widget)
from transaction import Install, digest, json_bytes

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "components"
SYSTEM = Path(os.getenv("OMARCHY_PATH") or "/usr/share/omarchy").resolve()
PALETTE = ".config/quickshell/command-palette"
SHELL = ".config/omarchy/shell.json"
HYPR = ".config/hypr/hyprland.lua"
NAME = "fibly-liquid-glass"
LINKS = {"Commons": "Commons", "Ui": "Ui", "services": "services", "NativeMenu": "plugins/menu"}
SHARED_TYPES = {
    "GlassOverlay.qml": {"fibly.osd", "fibly.image-picker"},
    "GlassPalette.qml": {widget(name) for name in COLOR_READERS},
    "GlassPlate.qml": {"fibly.osd", "fibly.notifications", "fibly.background", "fibly.menu"},
    "GlassMark.qml": {"fibly.menu", "fibly.notifications"},
    "Wallpaper.qml": {COLOR_SERVICE},
    "wallpaper.py": {COLOR_SERVICE},
}
DESCRIPTIONS = {
    "theme": "Lavender palette, shell tokens and two Denali wallpapers",
    "optics": "Hyprland acrylic, edges, refraction and motion",
    "gtk": "Dark GTK 3/4 menus and popovers",
    "bar": "Glass bar, layout editor, drawer, battery, calendar and tray",
    "controls": "Individual quick controls inside the bar and popouts (needs bar)",
    "resources": "CPU, memory, storage, temperature and network monitor",
    "workspaces": "Numbered workspaces with layout marks",
    "menu": "Omarchy command menu and optional menu button",
    "picker": "Image, wallpaper and theme gallery",
    "transitions": "Wallpaper renderer, transitions and desktop context menu",
    "launcher": "Super+Space web and app launcher, with stock app icons",
    "notifications": "Notification service with a clockwise lifetime outline",
    "osd": "Volume, brightness and status overlays",
    "media": "Now playing and controls (optional Spotify cover requests)",
    "icons": "Optional app and folder icon sets, built locally with Node",
    "proton-pass": "Shortcut for an existing Proton Pass installation",
    "sidecast": "Screen sharing widget for existing Sidecast installations",
    "lock": "Clock, date and refracting wallpaper lens on a local copy of Omarchy's lock",
    "files": "Folio browser, previews and dialogs (builds pinned source locally)",
}
PRESETS = {
    "theme": {"theme"},
    "wallpapers": {"picker", "transitions"},
    "bar": {"bar", "controls", "workspaces", "resources"},
    "full": set(DESCRIPTIONS) - {"icons", "sidecast", "proton-pass", "media", "lock", "files"},
}


def parse_list(value):
    chosen = {s.strip() for s in value.split(",") if s.strip()}
    unknown = chosen - DESCRIPTIONS.keys()
    if unknown or not chosen:
        raise ValueError("Select names from --list. Unknown selection: " + ", ".join(sorted(unknown)))
    return chosen


def choose(existing):
    print("Already installed:", ", ".join(sorted(existing)) or "none")
    for i, (name, detail) in enumerate(DESCRIPTIONS.items(), 1):
        print(f" {i:2}  {name:<15} {detail}")
    print("Enter numbers to add (for example 1 4 5), names, or +theme, +bar, +wallpapers, +full.")
    words = input("Add > ").replace(",", " ").split()
    if not words:
        raise ValueError("Nothing selected.")
    selected = set()
    for item in words:
        if item.startswith("+") and item[1:] in PRESETS:
            selected.update(PRESETS[item[1:]])
        elif item.isdigit() and 1 <= int(item) <= len(DESCRIPTIONS):
            selected.add(list(DESCRIPTIONS)[int(item)-1])
        else:
            selected |= parse_list(item)
    return selected


def preflight(parts):
    commands, required = set(), set()
    if parts & PLUGINS.keys() or "launcher" in parts:
        commands |= {"qs", "omarchy-shell"}
        required |= {"shell/Ui/BarWidget.qml", "shell/Commons", "shell/services",
                     "config/omarchy/shell.json"}
    if parts & {"optics", "launcher", "files"}:
        commands.add("hyprctl")
        required.add("default/hypr/bootstrap.lua")
    if "theme" in parts:
        commands.add("omarchy-theme-set")
    if "files" in parts:
        commands |= {"pacman", "git", "pkg-config", "cmake", "make", "c++"}
    if "lock" in parts:
        required.add("shell/plugins/lock/manifest.json")
    if "picker" in parts:
        required.add("shell/plugins/image-picker/list.sh")
    if parts & (COLOR_READERS | {"bar", "launcher", "picker"}):
        commands |= {"magick", "inotifywait", "ffmpeg"}
    if "launcher" in parts:
        required.add("shell/plugins/menu")
        commands |= {"flock", "bash", "notify-send"}
    if "icons" in parts:
        commands.add("node")
        required.add("icons/papercraft")
    if "proton-pass" in parts:
        commands |= {"gtk-launch", "gio", "notify-send"}
    if "sidecast" in parts:
        commands |= {"avahi-browse", "sidecast"}
        required |= {"/usr/lib/sidecast/castmirror", "/usr/lib/sidecast/doubletake"}
    missing = [cmd for cmd in sorted(commands)
               if not shutil.which(cmd) and not os.access(SYSTEM / "bin" / cmd, os.X_OK)]
    missing += [str(SYSTEM / p) for p in sorted(required) if not (SYSTEM / p).exists()]
    if missing:
        raise ValueError("Missing prerequisites: " + ", ".join(missing))
    if "files" in parts:
        folio.prerequisites()
    if "launcher" in parts and not shutil.which("socat"):
        print("Optional socat is unavailable. Launcher will use Quickshell IPC.")


def plugin_files(tx, plugin, modules_to_scan=(), *, refresh_lock=True):
    """Assemble a revision first, then publish its manifest in one rename.

    A Quickshell reload may retain compiled QML and imports at old URLs.
    Use the content of the entire plugin to version its UI directory.
    """
    src = SOURCE / "plugins" / plugin
    dest = ".config/omarchy/plugins/" + plugin
    if plugin == widget("lock") and not refresh_lock and "lock" in tx.before["parts"]:
        return {name: entry["installed"] for name, entry in tx.before["files"].items()
                if name.startswith(lockscreen.PLUGIN)}
    # The partial lock source must never be discovered as a standalone
    # plugin before its native dependencies have been assembled.
    manifest_file = "manifest.json.in" if plugin == widget("lock") else "manifest.json"
    manifest = json.loads((src / manifest_file).read_bytes())
    if manifest["id"] != plugin:
        raise ValueError(f"Plugin identity mismatch in {src}")
    content = {}
    if plugin == widget("lock"):
        for name in ("Service.qml", "LockView.qml", "LockClock.qml", "LockLens.qml"):
            path = src / name
            if not path.is_file() or path.is_symlink() or not path.stat().st_size:
                raise ValueError(f"Incomplete lock extension at {path}")
        for key, data in lockscreen.native_files(SYSTEM).items():
            content[key] = tx.blob(data)
        # Ship the identical lens used in the Qt reference library. Never
        # degrade to only the background override on a partial download.
        for key in ("GlassLens.qml", "GlassLens.frag.qsb"):
            asset = ROOT / "library/qml" / key
            if not asset.is_file() or asset.is_symlink() or not asset.stat().st_size:
                raise ValueError(f"Incomplete lock material at {asset}")
            content[key] = tx.blob(asset.read_bytes())
    for path in sorted(src.rglob("*")):
        rel = path.relative_to(src).as_posix()
        if rel == "manifest.json" or any(p.startswith((".", "__")) for p in Path(rel).parts):
            continue
        if path.suffix not in {".qml", ".js", ".py", ".json", ".qsb", ".frag"}:
            continue
        if path.is_symlink() or not path.is_file() or rel in content:
            raise ValueError(f"Unexpected plugin file at {path}")
        content[rel] = tx.blob(path.read_bytes(), 0o755 if path.name == "fetch-cover.py" else 0o644)
    for filename, consumers in SHARED_TYPES.items():
        if plugin in consumers:
            path = SOURCE / "common" / filename
            if path.is_symlink() or not path.is_file() or filename in content:
                raise ValueError(f"Missing or ambiguous shared component {path}")
            content[filename] = tx.blob(path.read_bytes())
    if modules_to_scan:
        # Omarchy scans imports on the first visit to each module. Register
        # the selected directories during the first scan, before the shell
        # starts loading panels and widgets concurrently. Keep the inventory
        # separate so the bar itself never depends on optional modules.
        imports = [f'import "../../{path}" as GlassModule{i}'
                   for i, path in enumerate(modules_to_scan)]
        index = "\n".join(["// Generated by Liquid Glass for Omarchy discovery.",
                           "import QtQml", *imports, "QtObject {}", ""])
        content["ShellImports.qml"] = tx.blob(index.encode())
    # Publish each directory's type list with the UI. This lets the engine
    # read local files directly, including widgets loaded on first expansion.
    modules = {}
    for path in sorted(Path(key) for key in content if key.endswith(".qml")):
        modules.setdefault(path.parent, []).append(f"{path.stem} 1.0 {path.name}\n")
    for folder, lines in modules.items():
        content[(folder / "qmldir").as_posix()] = tx.blob("".join(lines).encode())
    version = "ui_" + digest(json_bytes(content))[:16]
    for kind, entry in manifest["entryPoints"].items():
        if entry not in content:
            raise ValueError(f"Missing {kind} entry point in {src}")
        manifest["entryPoints"][kind] = f"{version}/{entry}"
    result = {f"{dest}/{version}/{key}": value for key, value in content.items()}
    result[f"{dest}/manifest.json"] = tx.blob(json_bytes(manifest))
    return result


def plugin_set(tx, names, *, refresh_lock=True):
    """Publish the entry module after its selected sibling revisions exist."""
    names = set(names)
    first = next((p for p in (widget("bar"), COLOR_SERVICE) if p in names), None)
    result = {}
    for name in sorted(names - {first}):
        result.update(plugin_files(tx, name, refresh_lock=refresh_lock))
    if first:
        prefix = Path(".config/omarchy/plugins")
        directories = sorted(Path(p).parent.relative_to(prefix).as_posix()
                             for p in result if p.endswith("/qmldir"))
        result.update(plugin_files(tx, first, directories))
    return result


def files(tx, parts, refresh):
    result = {}

    def add(src, dest):
        if src.is_symlink() or not src.is_file():
            raise ValueError(f"Expected a regular release file at {src}")
        mode = 0o755 if src.name in {"toggle", "pi-prompt", "fetch-cover.py"} else 0o644
        result[dest] = tx.blob(src.read_bytes(), mode)

    def tree(source, dest, types=()):
        if not source.is_dir():
            raise ValueError(f"Incomplete release at {source}")
        for path in sorted(source.rglob("*")):
            rel = path.relative_to(source)
            if not path.is_file() or any(p.startswith((".", "__")) for p in rel.parts):
                continue
            if types and path.suffix not in types and path.name not in types:
                continue
            add(path, f"{dest}/{rel}")

    if "theme" in parts:
        for path in ("colors.toml", "shell.toml", "backgrounds/1-first-light.jpg",
                     "backgrounds/2-aurora-ribbons.jpg"):
            add(ROOT / path, ".config/omarchy/themes/" + NAME + "/" + path)
        if (ROOT / "preview.png").exists():
            add(ROOT / "preview.png", f".config/omarchy/themes/{NAME}/preview.png")
    names = {widget(part) for part in parts & PLUGINS.keys()}
    if needs_sampler(parts):
        names.add(COLOR_SERVICE)
    result.update(plugin_set(tx, names, refresh_lock="lock" in refresh))
    if parts & {"bar", "picker", "launcher"}:
        add(SOURCE / "common/wallpaper.py", f"{PALETTE}/wallpaper.py")
    if "launcher" in parts:
        add(SOURCE / "common/Wallpaper.qml", f"{PALETTE}/Wallpaper.qml")
        tree(SOURCE / "launcher", PALETTE, {".js", ".qml", ".svg", ".py", "toggle", "pi-prompt"})
        for link, target in LINKS.items():
            result[f"{PALETTE}/{link}"] = {"link": str(SYSTEM / "shell" / target)}
        add(SOURCE / "hyprland/launcher.lua", ".config/hypr/fibly-launcher.lua")
    if "optics" in parts:
        for name in ("glass", "borders"):
            add(SOURCE / "hyprland" / f"{name}.lua", ".config/hypr/fibly-" + name + ".lua")
    if "files" in parts:
        result.update(folio.payload(tx, refresh="files" in refresh))
        add(SOURCE / "hyprland/files.lua", ".config/hypr/fibly-files.lua")
    else:
        tx.after.pop("filesBuild", None)
    if "gtk" in parts:
        for version in (3, 4):
            add(SOURCE / f"gtk/gtk{version}.css", f".config/gtk-{version}.0/fibly-glass.css")
    if "icons" in parts:
        with tempfile.TemporaryDirectory() as temp:
            subprocess.run(["node", SOURCE / "icons/build.mjs", temp, SYSTEM / "icons/papercraft"], check=True)
            tree(Path(temp) / "theme/FiblyGlass", ".local/share/icons/FiblyGlass")
            tree(Path(temp) / "set/liquid-glass", ".config/omarchy/icons/liquid-glass")
    return result


def block(data, body, css=False):
    """Replace one bounded block and keep all unrelated settings byte-for-byte."""
    def tag(side):
        return f"/* fibly-liquid-glass {side} */" if css else f"-- fibly-liquid-glass {side}"
    start, end = tag("begin"), tag("end")
    text = data.decode()
    newline = "\r\n" if "\r\n" in text else "\n"
    if start in text or end in text:
        if text.count(start) != 1 or text.count(end) != 1 or text.index(end) < text.index(start):
            raise ValueError("Malformed Liquid Glass block. Inspect your config before proceeding.")
        before, rest = text.split(start)
        _, after = rest.split(end)
        text = before + after.removeprefix(newline)
    if not body:
        return text.encode()
    addition = newline.join([start, *body, end, ""])
    if css:
        # Respect Omarchy's own GTK glass import and override it afterwards.
        match = re.search(r"/\* omarchy-glass end \*/\r?\n", text)
        at = match.end() if match else 0
        return (text[:at] + addition + text[at:]).encode()
    return (text + (newline if text and not text.endswith("\n") else "") + addition).encode()


def hypr_config(parts):
    lines = []
    if "launcher" in parts:
        lines.append('require("hypr.fibly-launcher")')
    if "optics" in parts:
        settings = ", ".join(name + " = true" for name in sorted(parts & {
            "bar", "launcher", "menu", "notifications", "osd", "picker", "transitions"}))
        lines.extend(['require("hypr.fibly-borders")',
                      'assert(loadfile(os.getenv("HOME") .. "/.config/hypr/fibly-glass.lua"))({' + settings + '})'])
    if "files" in parts:
        lines.append('require("hypr.fibly-files")')
    return lines


def plan(tx, parts, fresh=False, replace=False, refresh=None):
    old = set(tx.before["parts"])
    refresh = parts if refresh is None else set(refresh) | (parts - old)
    if "controls" in parts and "bar" not in parts:
        raise ValueError("Individual controls need the Glass Bar. Include bar or remove controls too.")
    if fresh and "bar" not in parts:
        raise ValueError("--layout glass requires bar.")
    preflight(parts - old)
    tx.after["parts"] = sorted(parts)
    desired = files(tx, parts, refresh)
    for name, target in desired.items():
        tx.manage(name, target, replace=replace)

    touched = set(tx.before.get("userFields", []))

    def settings(now, base, prev):
        def read(data):
            return validate(json.loads(data if data.strip() else default))

        config = read(now)
        previous = read(prev)
        original = read(base)
        for field in ("plugins", "disabledPlugins", "cloneSourceRestores"):
            if config.get(field) != previous.get(field):
                touched.add(field)
        for field in ("layout", "removedWidgets", "id", "position", "background"):
            if config.get("bar", {}).get(field) != previous.get("bar", {}).get(field):
                touched.add(field)
        if fresh:
            touched.difference_update({"layout", "removedWidgets", "id", "position", "background"})
        if parts & (REPLACEMENTS | WIDGETS.keys() | {"bar"}) and "layout" not in config.get("bar", {}):
            config.setdefault("bar", {})["layout"] = read(default)["bar"]["layout"]
        result = merge(config, original, previous, old, parts, fresh, touched)
        return now if validate(result) == read(now) else json_bytes(result)

    if (parts | old) & PLUGINS.keys():
        default = (SYSTEM / "config/omarchy/shell.json").read_bytes()
        tx.shared(SHELL, settings, bool(parts & PLUGINS.keys()), default)
        if touched and parts & PLUGINS.keys():
            tx.after["userFields"] = sorted(touched)
        else:
            tx.after.pop("userFields", None)
    lines = hypr_config(parts)
    if "lock" in refresh or "lock" in old - parts:
        theme = (ROOT / "shell.toml").read_text()
        tx.shared(lockscreen.TOKENS,
                  lambda now, *_: lockscreen.edit_tokens(now, theme, "lock" in parts),
                  "lock" in parts)
    if lines and not tx.path(HYPR).exists():
        default = (SYSTEM / "config/hypr/hyprland.lua").read_bytes()
    else:
        default = b""
    tx.shared(HYPR, lambda now, *_: block(now, lines), bool(lines), default)
    css = ['@import url("fibly-glass.css");'] if "gtk" in parts else []
    for version in (3, 4):
        tx.shared(f".config/gtk-{version}.0/gtk.css", lambda now, *_: block(now, css, True), bool(css))
    # Retire obsolete payloads only after shell and compositor references change.
    for name, entry in tx.before["files"].items():
        if not entry["shared"] and name not in desired:
            tx.manage(name, None, replace=replace)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    actions = parser.add_mutually_exclusive_group()
    actions.add_argument("--components", metavar="A,B", help="add or update components")
    actions.add_argument("--preset", choices=PRESETS, help="add a curated group")
    actions.add_argument("--choose", action="store_true", help="interactive selection")
    actions.add_argument("--remove", metavar="A,B", help="remove selected components")
    actions.add_argument("--uninstall", action="store_true", help="remove all managed components")
    actions.add_argument("--rollback", action="store_true", help="undo the last transaction")
    actions.add_argument("--list", action="store_true", help="list components and presets")
    actions.add_argument("--status", action="store_true", help="show installed components and modifications")
    parser.add_argument("--layout", choices=("keep", "glass"), default="keep",
                        help="keep existing positions or opt into a fresh glass layout")
    parser.add_argument("--home", default=str(Path.home()), help="target an existing staging home")
    parser.add_argument("--files-source", type=Path, help="use a local Git checkout of Folio for an offline build")
    parser.add_argument("--check", action="store_true", help="check all selected prerequisites")
    parser.add_argument("--replace", action="store_true", help="back up and replace conflicting payload files")
    parser.add_argument("--apply", action="store_true", help="write the plan (default is a dry run)")
    parser.add_argument("--verbose", action="store_true", help="show every planned path")
    args = parser.parse_args()
    if args.list:
        for key, detail in DESCRIPTIONS.items():
            print(f"{key:<15} {detail}")
        print("\nPresets")
        for key, parts in PRESETS.items():
            print(f"{key:<15}", ", ".join(sorted(parts)))
        return
    if args.apply and os.geteuid() == 0:
        raise ValueError("Run as the target desktop user. No sudo required.")
    tx = Install(args.home)
    parts = set(tx.before["parts"])
    if args.status:
        print("Installed:", ", ".join(sorted(parts)) or "none")
        for path, spec in tx.before["files"].items():
            if tx.inspect(path) != spec["installed"]:
                print("Modified:", path)
        if "lock" in parts:
            try:
                current = plugin_files(tx, widget("lock"), refresh_lock=False)
                expected = plugin_files(tx, widget("lock"))
                colors = tx.data(tx.before["files"][lockscreen.TOKENS]["installed"])
                updated = lockscreen.edit_tokens(colors, (ROOT / "shell.toml").read_text(), True)
                if current != expected or colors != updated:
                    print("Omarchy lock or glass material changed. Refresh --components lock from your unlocked desktop.")
            except (OSError, ValueError) as error:
                print("Review the installed lock:", error)
        if "files" in parts:
            receipt = tx.before["filesBuild"]
            if not Path(receipt["package"]).is_file():
                print("Folio package changed. Files falls back to /usr/bin/folio. Check compatibility before rebuilding.")
            elif receipt["recipe"] != folio.recipe():
                print("Files sources changed. Refresh --components files to rebuild.")
        return
    if args.rollback:
        tx.undo()
    else:
        selection = None
        if args.uninstall:
            parts.clear()
        elif args.remove:
            parts -= parse_list(args.remove)
            selection = set()
        elif args.choose:
            selection = choose(parts)
        elif args.preset:
            selection = PRESETS[args.preset]
        elif args.components:
            selection = parse_list(args.components)
        elif not parts:
            parts = PRESETS["theme"]
        if selection:
            parts |= selection
        if args.check:
            preflight(parts)
            print("Prerequisites present.")
        plan(tx, parts, args.layout == "glass", args.replace, refresh=selection)
        if args.files_source and folio.pending(tx):
            folio.check_source(args.files_source)
    print("Target:", tx.home)
    print("Selected:", ", ".join(tx.after["parts"]) or "none")
    if folio.pending(tx):
        print(f"Apply builds Folio {folio.VERSION} from", args.files_source or folio.URL, "at", folio.COMMIT)
    if "lock" in set(tx.after["parts"]) - set(tx.before["parts"]):
        print("Lock uses a local clone of your installed Omarchy lock. Refresh it after Omarchy updates.")
    print(f"{len(tx.changes)} file change" + ("" if len(tx.changes) == 1 else "s"))
    for path, (old, new) in tx.changes.items():
        if args.verbose or path in (SHELL, HYPR) or path.endswith("/gtk.css"):
            print("  " + ("create" if old is None else "remove" if new is None else "update"), path)
    if args.layout == "glass":
        print("This replaces bar positions and drawer contents with the reference layout.")
    if not args.apply:
        if args.choose:
            replay = [sys.executable, sys.argv[0]]
            for word in sys.argv[1:]:
                if word == "--choose":
                    replay.extend(["--components", ",".join(sorted(selection))])
                else:
                    replay.append(word)
            print("Dry run. Apply this selection with\n ", shlex.join(replay + ["--apply"]))
        else:
            print("Dry run. Re-run with --apply to write this plan.")
        return
    if folio.pending(tx):
        lockscreen.guard_live_change(tx)
        folio.build_pending(tx, args.files_source)
    lockscreen.guard_live_change(tx)
    tx.commit(args.rollback)
    print("Verified. No applications were restarted.")
    if tx.changes:
        old, new = set(tx.before["parts"]), set(tx.after["parts"])
        if "theme" in new and "theme" not in old:
            print("Optional theme and wallpaper switch: omarchy-theme-set", NAME)
        if HYPR in tx.changes:
            print("Reload Hyprland: hyprctl reload config-only && hyprctl configerrors")
        if (old | new) & PLUGINS.keys():
            print("Start a new session, or restart the shell while unlocked: omarchy-restart-shell")
        if "launcher" in new - old:
            print(f"Warm the launcher: ~/{PALETTE}/toggle --warm")
        elif "launcher" in old and any(path.startswith(PALETTE + "/") for path in tx.changes):
            print("Start a new session to replace or retire the running launcher.")
        if "gtk" in old | new:
            print("GTK apps pick up CSS changes at next launch.")
        if folio.RUNNER in tx.changes or folio.BINARY in tx.changes:
            print("Open Files again. Existing chooser and file manager services use the new version on next login.")
        if any(k.startswith(lockscreen.PLUGIN) for k in tx.changes):
            print("Verify with omarchy-shell lock status. Test using omarchy-shell lock preview and click to close.")


if __name__ == "__main__":
    try:
        main()
    except (ValueError, KeyError, TypeError, OSError, EOFError, subprocess.CalledProcessError) as exc:
        sys.exit(f"Liquid Glass: {exc}")
