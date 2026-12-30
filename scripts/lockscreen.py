"""Build an opt-in visual clone from this machine's installed Omarchy lock."""
import json
from pathlib import Path
import re
import subprocess
import tomllib

TOKENS = ".config/omarchy/shell.toml"
PLUGIN = ".config/omarchy/plugins/fibly.lock/"
NATIVE = {"SystemLockService.qml": "Service.qml", "SystemLockView.qml": "LockView.qml",
          "FingerprintModel.js": "FingerprintModel.js"}
BEGIN = "# fibly-liquid-glass lock begin"
END = "# fibly-liquid-glass lock end"


def native_files(system):
    """Keep the service, native view and helper byte-identical to the OS."""
    root = system / "shell/plugins/lock"
    if not (root / "manifest.json").is_file():
        raise ValueError("The Omarchy lock service is missing. Leave lock unselected.")
    manifest = json.loads((root / "manifest.json").read_bytes())
    if (manifest.get("id") != "omarchy.lock" or manifest.get("keepLoaded") is not True
            or manifest.get("kinds") != ["service"]
            or manifest.get("entryPoints") != {"service": "Service.qml"}
            or manifest.get("omarchy", {}).get("capabilities") != ["authentication"]):
        raise ValueError("This release needs the supported Omarchy lock plugin. No lock changes made.")
    found = {p.relative_to(root).as_posix() for p in root.rglob("*")
             if p.suffix in (".qml", ".js", ".mjs")}
    if found != set(NATIVE.values()):
        raise ValueError("Omarchy's lock module has changed. Check compatibility before updating lock.")
    source = {dest: (root / name).read_bytes() for dest, name in NATIVE.items()}
    if (b"LockView {" not in source["SystemLockService.qml"]
            or not all(token in source["SystemLockView.qml"] for token in
                       (b"property bool loadBackground:", b"property int fieldHeight:",
                        b"inputBorderSpec:", b"property bool errorState:", b"BorderSurface {",
                        b'objectName: "lockWallpaper"', b'objectName: "fingerprintUnavailableNotice"'))):
        raise ValueError("This lock view has a different layout. Keep the native version.")
    return source


def edit_tokens(current, theme, enabled):
    """A single reversible override for the field, never a second [lock] table."""
    text = current.decode()
    newline = "\r\n" if "\r\n" in text else "\n"
    if BEGIN in text or END in text:
        if text.count(BEGIN) != 1 or text.count(END) != 1 or text.index(END) < text.index(BEGIN):
            raise ValueError("Review the incomplete lock block in shell.toml before continuing.")
        before, rest = text.split(BEGIN)
        _, after = rest.split(END)
        text = before + after.removeprefix(newline)
    if not enabled:
        return text.encode()
    if "lock" in tomllib.loads(text):
        raise ValueError("Your shell.toml already has a [lock] section. Preserve it or merge the lock colors first.")
    table = re.search(r"(?ms)^\[lock\]\s*\n.*?(?=^\[|\Z)", theme)
    if not table:
        raise ValueError("The release has no [lock] colors.")
    block = newline.join([BEGIN, *table.group().strip().splitlines(), END, ""])
    merged = text + (newline if text and not text.endswith("\n") else "") + block
    if tomllib.loads(merged).get("lock") != tomllib.loads(theme).get("lock"):
        raise ValueError("Could not merge the lock colors into shell.toml.")
    return merged.encode()


def guard_live_change(tx):
    """Never switch a running lock. Only the real desktop needs an IPC check."""
    if tx.home != Path.home().resolve():
        return
    if not any(k.startswith(PLUGIN) or k == TOKENS for k in tx.changes):
        return
    try:
        status = json.loads(subprocess.check_output(
            ["omarchy-shell", "lock", "status"], timeout=4, stderr=subprocess.DEVNULL))
    except (ValueError, OSError, subprocess.SubprocessError) as exc:
        raise ValueError("Couldn't verify the active Omarchy lock. Apply from your unlocked desktop.") from exc
    flags = ("locked", "requested", "pending", "secure", "sessionLocked", "authenticating")
    if not isinstance(status, dict) or any(status.get(key) is not False for key in flags):
        raise ValueError("Unlock the session before changing the lock component.")
