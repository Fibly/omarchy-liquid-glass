"""Small private journal for reversible, idempotent installs."""
from contextlib import contextmanager
import fcntl
import hashlib
import json
import os
from pathlib import Path
import stat
import tempfile
import time

STATE = ".local/state/omarchy-liquid-glass"
EMPTY = {"parts": [], "files": {}, "folders": [], "last": None}


def json_bytes(obj):
    return (json.dumps(obj, ensure_ascii=False, indent=2) + "\n").encode()


def digest(data):
    return hashlib.sha256(data).hexdigest()


def atomic(path, data, mode):
    with tempfile.NamedTemporaryFile(prefix=".glass-", dir=path.parent, delete=False) as handle:
        tmp = Path(handle.name)
        try:
            handle.write(data)
            handle.flush()
            os.fsync(handle.fileno())
            handle.close()
            tmp.chmod(mode & 0o777)
            tmp.replace(path)
        finally:
            tmp.unlink(missing_ok=True)


class Install:
    def __init__(self, home):
        self.home = Path(home).expanduser().resolve()
        if not self.home.is_dir() or self.home.parent == self.home:
            raise ValueError("Use an existing, non-root home directory.")
        self.state = self.path(STATE + "/current.json").parent
        self.marker = self.state / "current.json"
        self.cache = {}
        self.changes = {}
        self.directories = set()
        self.before = self.read_state()
        self.after = json.loads(json.dumps(self.before))

    def path(self, rel):
        file = Path(rel)
        if file.is_absolute() or ".." in file.parts or not file.parts or file.parts[0] not in (".config", ".local"):
            raise ValueError(f"Invalid installation path {rel!r}")
        path = self.home / file
        if path.parent.resolve() != path.parent:
            raise ValueError(f"Refusing to write through a linked directory at {path.parent}")
        return path

    def read_state(self):
        if self.marker.is_symlink():
            raise ValueError(f"Unexpected symlink at {self.marker}")
        return json.loads(self.marker.read_bytes()) if self.marker.exists() else EMPTY

    def blob(self, data, mode=0o644):
        key = digest(data)
        self.cache[key] = data
        return {"hash": key, "mode": mode}

    def data(self, spec):
        if spec is None:
            return None
        key = spec["hash"]
        if key not in self.cache:
            if len(key) != 64 or not all(x in "0123456789abcdef" for x in key):
                raise ValueError("Malformed backup index")
            data = self.path(STATE + "/objects/" + key).read_bytes()
            if digest(data) != key:
                raise ValueError(f"Backup failed its checksum {key}")
            self.cache[key] = data
        return self.cache[key]

    def inspect(self, rel):
        path = self.path(rel)
        if path.is_symlink():
            return {"link": os.readlink(path)}
        if not path.exists():
            return None
        if not path.is_file():
            raise ValueError(f"Expected a regular file at {path}")
        return self.blob(path.read_bytes(), stat.S_IMODE(path.stat().st_mode))

    def schedule(self, rel, current, target):
        if current == target:
            return
        if target and "hash" in target:
            self.data(target)
        self.changes[rel] = (current, target)
        if target:
            folder = self.path(rel).parent
            while folder != self.home and not folder.exists():
                self.directories.add(str(folder.relative_to(self.home)))
                folder = folder.parent

    def manage(self, rel, spec, *, shared=False, replace=False):
        now = self.inspect(rel)
        entry = self.before["files"].get(rel)
        was = entry["installed"] if entry else None
        first = entry["original"] if entry else now
        if not shared and now != was and now is not None and spec != now and not replace:
            raise ValueError(f"Existing or edited file at ~/{rel}. Review it before using --replace.")
        if spec is None:
            self.after["files"].pop(rel, None)
            spec = first
        else:
            self.after["files"][rel] = {"original": first, "installed": spec, "shared": shared}
        self.schedule(rel, now, spec)

    def shared(self, rel, transform, keep, default=b""):
        """Merge a configuration file. Restore original bytes for untouched files."""
        entry = self.before["files"].get(rel)
        if not entry and not keep:
            return
        now = self.inspect(rel)
        first = entry["original"] if entry else now
        previous = entry["installed"] if entry else now
        if any(i and "link" in i for i in (first, previous, now)):
            raise ValueError(f"Manage the linked config ~/{rel} manually before installing.")
        if entry and not now:
            raise ValueError(f"Managed config ~/{rel} was removed. Restore it before continuing.")
        current = self.data(now)
        original = self.data(first)
        if not keep and now == previous and not entry.get("edited"):
            result = original
        else:
            result = transform(current if now else default, original if first else default,
                               self.data(previous) if previous else default)
        if keep:
            edited = bool(entry and (entry.get("edited") or now != previous))
            self.manage(rel, self.blob(result, now["mode"] if now else 0o644), shared=True)
            if edited:
                self.after["files"][rel]["edited"] = True
        else:
            self.after["files"].pop(rel, None)
            if result == original or (first is None and not result.strip()):
                target = first
            else:
                target = self.blob(result, now["mode"] if now else 0o644)
            self.schedule(rel, now, target)

    def undo(self):
        record = self.before.get("last")
        if not record or not record.isdecimal():
            raise ValueError("There is no transaction to roll back.")
        log = json.loads(self.path(STATE + "/journal/" + record + ".json").read_bytes())
        self.after = log["before"]
        for name, (old, planned) in log["changes"].items():
            now = self.inspect(name)
            if now != planned:
                raise ValueError(f"~/{name} changed since installation. Use --remove or --uninstall to merge changes.")
            self.schedule(name, now, old)

    def write_one(self, rel, spec):
        path = self.path(rel)
        if spec is None:
            path.unlink(missing_ok=True)
            return
        path.parent.mkdir(parents=True, exist_ok=True)
        if "link" in spec:
            with tempfile.TemporaryDirectory(prefix=".glass-", dir=path.parent) as tmp:
                link = Path(tmp) / "link"
                link.symlink_to(spec["link"])
                link.replace(path)
        else:
            atomic(path, self.data(spec), spec["mode"])

    @contextmanager
    def lock(self):
        self.state.mkdir(mode=0o700, parents=True, exist_ok=True)
        if self.state.stat().st_uid != os.getuid() or self.state.stat().st_mode & 0o077:
            raise ValueError(f"Expected a private state directory (mode 700) at {self.state}")
        with (self.state / "lock").open("a") as handle:
            fcntl.flock(handle, fcntl.LOCK_EX)
            if self.read_state() != self.before:
                raise ValueError("Installation changed while preparing this plan. Try again.")
            yield

    def commit(self, rollback=False):
        if any(new and "build" in new for _, new in self.changes.values()):
            raise ValueError("Complete pending builds before committing an install.")
        if self.after == self.before and not self.changes:
            return
        with self.lock():
            changed = []
            if not rollback:
                record = str(time.time_ns())
                for sub in ("objects", "journal"):
                    self.path(STATE + "/" + sub + "/file").parent.mkdir(mode=0o700, exist_ok=True)
                for key, value in self.cache.items():
                    dest = self.state / "objects" / key
                    if not dest.exists():
                        atomic(dest, value, 0o600)
                    elif dest.is_symlink() or digest(dest.read_bytes()) != key:
                        raise ValueError(f"Damaged backup object {key}")
                log = {"before": self.before, "changes": self.changes}
                atomic(self.state / "journal" / (record + ".json"), json_bytes(log), 0o600)
                self.after["last"] = record
                # Stop tracking a directory once its final managed child is
                # retired. A folder created later at that path is the user's.
                parents = {str(p) for name in self.after["files"] for p in Path(name).parents}
                self.after["folders"] = sorted((set(self.before["folders"]) | self.directories) & parents)
            try:
                for name, (old, new) in self.changes.items():
                    if old != self.inspect(name):
                        raise ValueError(f"~/{name} changed during installation. Try again.")
                    self.write_one(name, new)
                    changed.append(name)
                if any(self.inspect(name) != new for name, (_, new) in self.changes.items()):
                    raise ValueError("Installed files failed verification.")
                atomic(self.marker, json_bytes(self.after), 0o600)
            except BaseException:
                for name in reversed(changed):
                    old, new = self.changes[name]
                    if self.inspect(name) == new:
                        self.write_one(name, old)
                self.prune(self.directories)
                raise
            self.prune(set(self.before["folders"]) | self.directories)

    def prune(self, folders):
        for rel in sorted(folders, key=lambda x: len(Path(x).parts), reverse=True):
            try:
                self.path(rel).rmdir()  # Only empty, installer-created directories.
            except OSError:
                pass
