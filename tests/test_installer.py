"""Everything under the mock home is disposable. No running desktop required."""
from copy import deepcopy
from itertools import combinations
import json
import os
from pathlib import Path
import shlex
import subprocess
import sys
import tempfile
import tomllib
import unittest
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
import install
import layout
import folio
import lockscreen
from host_fixture import native_view
from layout import CONTROLS, PLUGINS, ident, merge
from transaction import Install, STATE

STOCK = {
    "version": 1, "plugins": [{"id": "other.clock"}],
    "idle": {"lock": 480}, "dock": {"pinned": ["local.desktop"]},
    "bar": {"position": "bottom", "background": "none", "layout": {
        "left": [{"id": "omarchy.menu"}, "omarchy.workspaces", {"id": "other.temp", "digits": 2}],
        "centerBegin": ["omarchy.indicators"],
        "center": [{"id": "omarchy.clock", "format": "HH.mm"}], "centerEnd": [],
        "right": ["omarchy.tray", "omarchy.power"],
    }},
}
BAR = install.PRESETS["bar"]
FULL = install.PRESETS["full"]


class Desktop(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="glass test ")
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.h = self.root / "test user"
        self.h.mkdir()
        self.system = self.root / "omarchy"
        self.system.mkdir()
        self.native = native_view(self.system)
        self.package_marker = self.root / "installed package"
        self.package_marker.touch()
        self.built = self.root / "folio"
        self.built.write_text('#!/bin/sh\nprintf "themed %s\\n" "$@"\n')
        self.compile_files = mock.Mock(return_value=self.built)
        files_host = mock.patch.multiple(folio, package=lambda: self.package_marker,
                                         compile_files=self.compile_files)
        files_host.start()
        self.addCleanup(files_host.stop)
        for name in install.LINKS.values():
            (self.system / "shell" / name).mkdir(parents=True)
        for name, data in (
            (install.SHELL, json.dumps(STOCK, ensure_ascii=False) + "\n"),
            (install.HYPR, '-- custom settings, keep line endings\r\nrequire("hypr.input")\r\n'),
        ):
            self.write(name, data)
            expected = self.system / name[1:]
            expected.parent.mkdir(parents=True, exist_ok=True)
            expected.write_bytes(data.encode())
        self.overrides = mock.patch.multiple(install, SYSTEM=self.system, preflight=lambda parts: None)
        self.overrides.start()
        self.addCleanup(self.overrides.stop)

    def write(self, path, data):
        f = self.h / path
        f.parent.mkdir(parents=True, exist_ok=True)
        f.write_bytes(data.encode())
        return f

    def config(self):
        return json.loads((self.h / install.SHELL).read_bytes())

    def select(self, parts, **kwargs):
        tx = Install(self.h)
        install.plan(tx, parts, **kwargs)
        folio.build_pending(tx, None)
        tx.commit()
        return tx

    def state(self):
        return {str(p.relative_to(self.h)): (os.readlink(p) if p.is_symlink() else p.read_bytes())
                for p in self.h.rglob("*") if (p.is_file() or p.is_symlink())
                and not p.is_relative_to(self.h / STATE)}

    def test_dry_run_never_writes(self):
        before = self.state()
        tx = Install(self.h)
        install.plan(tx, FULL, fresh=True)
        self.assertGreater(len(tx.changes), 100)
        self.assertEqual(before, self.state())
        self.assertFalse((self.h / STATE).exists())

    def test_idempotence_and_exact_removal(self):
        before = self.state()
        self.select(FULL, fresh=True)
        self.assertEqual(self.select(FULL, fresh=True).changes, {})
        self.assertTrue((self.h / install.PALETTE / "toggle").stat().st_mode & 0o100)
        self.assertTrue((self.h / install.PALETTE / "Ui").samefile(self.system / "shell/Ui"))
        self.assertEqual((self.h / STATE).stat().st_mode & 0o777, 0o700)
        self.select(set())
        self.assertEqual(before, self.state())
        self.assertFalse((self.h / ".config/omarchy/plugins").exists())

    def test_no_existing_config(self):
        (self.h / install.SHELL).unlink()
        (self.h / install.HYPR).unlink()
        self.select(FULL)
        self.assertEqual(self.config()["idle"], STOCK["idle"])
        self.assertIn('require("hypr.input")', (self.h / install.HYPR).read_text())
        self.select(set())
        self.assertEqual({}, self.state())

    def test_isolation(self):
        before = self.state()
        for part in install.DESCRIPTIONS.keys() - {"controls"}:
            with self.subTest(part=part):
                self.select({part})
                files = self.state()
                self.assertTrue(files.keys() - before.keys())
                if part not in PLUGINS:
                    self.assertEqual(self.config(), STOCK)
                if part not in {"launcher", "optics", "files"}:
                    self.assertEqual(files[install.HYPR], before[install.HYPR])
                if part not in {"launcher", "picker", "bar"}:
                    self.assertFalse((self.h / install.PALETTE).exists())
                self.select(set())
                self.assertEqual(self.state(), before)

    def test_regular_icons_survive_all_components(self):
        original = self.write(".local/share/icons/hicolor/scalable/apps/demo.svg", "personal")
        selected = self.write(".local/state/omarchy/current/icons.name", "original\n")
        desktop = self.write(".local/share/applications/demo.desktop", "[Desktop Entry]\nIcon=demo\n")
        tx = self.select(set(install.DESCRIPTIONS))
        self.assertFalse(any("/icons/" in name or name.endswith("icons.name") for name in tx.changes))
        self.assertEqual(original.read_text(), "personal")
        self.assertEqual(selected.read_text(), "original\n")
        self.assertEqual(desktop.read_text(), "[Desktop Entry]\nIcon=demo\n")

    def test_retire_old_icon_receipt(self):
        # Recreate an older receipt without a generator or real application art.
        local = ".local/share/icons/old/index.theme"
        managed = ".config/omarchy/icons/old/sample.svg.tpl"
        self.write(local, "prior")
        self.write(".config/omarchy/icons/old/keep.svg", "unmanaged")
        original = self.state()
        tx = Install(self.h)
        tx.after["parts"] = ["icons"]
        tx.manage(local, tx.blob(b"old theme"), replace=True)
        tx.manage(managed, tx.blob(b"old art"))
        tx.commit()
        previous = self.state()
        tx = Install(self.h)
        install.plan(tx, set(tx.before["parts"]))
        self.assertEqual(self.state(), previous)
        self.assertEqual(tx.after["parts"], [])
        tx.commit()
        self.assertEqual(self.state(), original)
        self.assertEqual(Install(self.h).before["files"], {})
        tx = Install(self.h)
        tx.undo()
        tx.commit(rollback=True)
        self.assertEqual(self.state(), previous)
        self.write(managed, "edited")
        with self.assertRaisesRegex(ValueError, "edited file"):
            self.select({"icons", "theme"})
        self.assertEqual((self.h / managed).read_text(), "edited")

    def test_files_build_commit_and_service_commands(self):
        before = self.state()
        tx = Install(self.h)
        install.plan(tx, {"files"})
        self.assertTrue(folio.pending(tx))
        self.compile_files.assert_not_called()
        self.assertEqual(before, self.state())
        with self.assertRaisesRegex(ValueError, "pending builds"):
            tx.commit()
        self.assertFalse((self.h / STATE).exists())
        folio.build_pending(tx, None)
        self.assertFalse(folio.pending(tx))
        tx.commit()
        self.assertEqual((self.h / folio.BINARY).read_bytes(), self.built.read_bytes())
        for name, argument in folio.DBUS.items():
            service = (self.h / (folio.SERVICES + name + ".service")).read_text().splitlines()
            self.assertIn("Name=" + name, service)
            self.assertEqual(shlex.split(service[2].removeprefix("Exec=")),
                             [str(self.h / folio.RUNNER), argument])
        self.assertEqual(self.select({"files"}).changes, {})
        self.compile_files.assert_called_once()
        self.select(set())
        self.assertEqual(before, self.state())

    def test_files_preserve_arguments_and_fall_back(self):
        self.select({"files"})
        launcher = self.h / folio.RUNNER
        self.assertTrue(os.access(launcher, os.X_OK))
        stock = self.root / "stock version"
        stock.write_text('#!/bin/sh\nprintf "stock %s\\n" "$@"\n')
        stock.chmod(0o755)
        script = launcher.read_text().replace("/usr/bin/folio", shlex.quote(str(stock)))

        def invoke(override=""):
            return subprocess.check_output(["/bin/sh", "-c", script, "folio", "two words", "a*b"],
                                           env={"HOME": str(self.h), "FIBLY_FILES_STOCK": override}, text=True)

        self.assertEqual(invoke(), "themed two words\nthemed a*b\n")
        self.assertEqual(invoke("1"), "stock two words\nstock a*b\n")
        self.package_marker.unlink()
        self.assertEqual(invoke(), invoke("1"))
        self.package_marker.touch()
        (self.h / folio.BINARY).unlink()
        self.assertEqual(invoke(), invoke("1"))

    def test_files_conflict_failed_build_and_concurrent_edit(self):
        runner = self.write(folio.RUNNER, "my existing launcher")
        before = self.state()
        with self.assertRaisesRegex(ValueError, "Existing or edited file"):
            self.select({"files"})
        self.compile_files.assert_not_called()
        self.compile_files.side_effect = OSError("compiler failed")
        with self.assertRaisesRegex(OSError, "compiler failed"):
            self.select({"files"}, replace=True)
        self.assertEqual(before, self.state())
        self.compile_files.side_effect = None
        tx = Install(self.h)
        install.plan(tx, {"files"}, replace=True)
        folio.build_pending(tx, None)
        runner.write_text("user edit")
        with self.assertRaisesRegex(ValueError, "changed during installation"):
            tx.commit()
        self.assertEqual(runner.read_text(), "user edit")
        self.assertFalse((self.h / folio.BINARY).exists())

    def test_lock_native_files_and_color_overlay(self):
        self.write(lockscreen.TOKENS, "[font]\r\nbase-size = 14\r\n")
        before = self.state()
        self.select({"lock"})
        root = self.h / lockscreen.PLUGIN
        manifest = json.loads((root / "manifest.json").read_text())
        self.assertEqual(manifest["omarchy"]["clonedFrom"], "omarchy.lock")
        self.assertTrue(manifest["keepLoaded"])
        entry = root / manifest["entryPoints"]["service"]
        for name, orig in lockscreen.NATIVE.items():
            self.assertEqual((entry.parent / name).read_bytes(), (self.native / orig).read_bytes())
        for name in ("GlassLens.qml", "GlassLens.frag.qsb"):
            self.assertEqual((entry.parent / name).read_bytes(), (ROOT / "library/qml" / name).read_bytes())
        self.assertTrue((entry.parent / "LockLens.qml").is_file())
        self.assertIn("omarchy.lock", self.config()["disabledPlugins"])
        self.assertIn("fibly.lock", self.config()["cloneSourceRestores"])
        self.assertEqual(self.config()["idle"], STOCK["idle"])
        self.assertEqual(self.config()["bar"], STOCK["bar"])
        colors = tomllib.loads((self.h / lockscreen.TOKENS).read_text())
        self.assertEqual(colors["font"]["base-size"], 14)
        self.assertEqual(colors["lock"], tomllib.loads((ROOT / "shell.toml").read_text())["lock"])
        self.assertEqual(self.select({"lock"}).changes, {})
        self.select(set())
        self.assertEqual(before, self.state())

    def test_lock_rejects_incomplete_lens_or_changed_markup(self):
        before = self.state()
        with mock.patch.object(install, "ROOT", self.root):
            with self.assertRaisesRegex(ValueError, "Incomplete lock material"):
                install.plugin_files(Install(self.h), "fibly.lock")
        view = self.native / "LockView.qml"
        view.write_text(view.read_text().replace("lockWallpaper", "differentBackground"))
        with self.assertRaisesRegex(ValueError, "different layout"):
            self.select({"lock"})
        self.assertEqual(self.state(), before)

    def test_lock_rejects_unknown_native_code_or_conflicting_settings(self):
        token_file = self.write(lockscreen.TOKENS, '[ "lock" ]\ntext = "#ffeedd"\n')
        before = self.state()
        with self.assertRaisesRegex(ValueError, "already has"):
            self.select({"lock"})
        self.assertEqual(self.state(), before)
        token_file.unlink()
        self.write(install.SHELL, json.dumps({**STOCK, "disabledPlugins": ["omarchy.lock"]}))
        with self.assertRaisesRegex(ValueError, "already disabled"):
            self.select({"lock"})
        self.write(install.SHELL, json.dumps(STOCK))
        (self.native / "NewType.qml").write_text("import QtQuick\nItem {}\n")
        with self.assertRaisesRegex(ValueError, "module has changed"):
            self.select({"lock"})
        self.assertFalse((self.h / STATE).exists())

    def test_optional_components_only_refresh_when_selected(self):
        before = self.state()
        self.select({"lock", "files"})
        (self.native / "Service.qml").write_text("import QtQuick\nItem { LockView {} } // v2\n")
        self.package_marker = self.root / "updated package"
        self.package_marker.touch()
        tx = self.select({"lock", "files", "theme"}, refresh={"theme"})
        self.assertFalse(any(name.startswith(lockscreen.PLUGIN) for name in tx.changes))
        self.compile_files.assert_called_once()
        tx = self.select({"lock", "files"}, refresh=set())
        self.assertFalse(any(name.startswith(lockscreen.PLUGIN) for name in tx.changes))
        self.compile_files.assert_called_once()
        tx = self.select({"lock", "files"})
        self.assertTrue(any(name.startswith(lockscreen.PLUGIN) for name in tx.changes))
        self.assertEqual(self.compile_files.call_count, 2)
        self.select(set())
        self.assertEqual(before, self.state())

    def test_lock_guard_requires_explicit_unlocked_status(self):
        tx = Install(self.h)
        install.plan(tx, {"lock"})
        safe = dict(locked=False, requested=False, pending=False, secure=False,
                    sessionLocked=False, authenticating=False)
        with mock.patch.object(Path, "home", return_value=self.h), \
                mock.patch.object(subprocess, "check_output") as ipc:
            ipc.return_value = json.dumps(safe)
            lockscreen.guard_live_change(tx)
            self.assertEqual(ipc.call_args.args[0], ["omarchy-shell", "lock", "status"])
            for status in [{**safe, flag: True} for flag in safe] + [{}, None, {"locked": False}]:
                ipc.return_value = json.dumps(status)
                with self.assertRaisesRegex(ValueError, "Unlock"):
                    lockscreen.guard_live_change(tx)
            ipc.side_effect = OSError("unavailable")
            with self.assertRaisesRegex(ValueError, "verify"):
                lockscreen.guard_live_change(tx)
        self.assertFalse((self.h / STATE).exists())

    def test_optional_rollback_and_preservation_of_post_install_preferences(self):
        original = self.state()
        self.select({"files", "lock"})
        installed = self.state()
        self.select({"files"})
        tx = Install(self.h)
        tx.undo()
        tx.commit(rollback=True)
        self.assertEqual(self.state(), installed)
        tx = Install(self.h)
        tx.undo()
        tx.commit(rollback=True)
        self.assertEqual(self.state(), original)
        self.select({"lock"})
        tokens = self.h / lockscreen.TOKENS
        tokens.write_text(tokens.read_text() + "[font]\nbase-size = 15\n")
        self.select(set())
        self.assertEqual(tomllib.loads(tokens.read_text()), {"font": {"base-size": 15}})

    def test_keep_positions_and_user_preferences(self):
        self.select(BAR | {"menu", "notifications"})
        config = self.config()
        self.assertEqual(config["dock"], STOCK["dock"])
        bar = config["bar"]
        self.assertEqual(bar["position"], "bottom")
        layout = bar["layout"]
        self.assertEqual(layout["left"][-1]["digits"], 2)
        self.assertEqual(layout["center"][0]["format"], "HH.mm")
        self.assertEqual(list(map(ident, layout["right"])), ["omarchy.tray", "fibly.resources", "omarchy.power"])
        self.assertEqual([x["items"][0] for x in layout["tray"]], list(CONTROLS))
        self.assertTrue(all(x["popout"] == "controls" for x in layout["tray"]))
        self.assertTrue(layout["centerBegin"][0]["modular"])
        self.assertIn("omarchy.menu", config["disabledPlugins"])
        self.assertEqual(sum(ident(i) == "fibly.menu" for i in config["plugins"]), 1)
        self.select(BAR)
        self.assertEqual(ident(self.config()["bar"]["layout"]["left"][0]), "omarchy.menu")
        self.select(set())
        self.assertEqual(self.config(), STOCK)

    def test_custom_indicator_selection(self):
        custom = deepcopy(STOCK)
        custom["bar"]["layout"]["centerBegin"] = [{"id": "omarchy.indicators", "items": ["Dnd", "NightLight"]}]
        self.write(install.SHELL, json.dumps(custom))
        self.select(BAR)
        self.assertEqual([t["items"] for t in self.config()["bar"]["layout"]["tray"]], [["Dnd"], ["NightLight"]])

    def test_do_not_readd_removed_widgets_on_update(self):
        self.select(BAR)
        config = self.config()
        layout = config["bar"]["layout"]
        item = layout["right"].pop(-2)
        config["bar"]["removedWidgets"] = [{"entry": item, "region": "right", "index": 1}]
        self.write(install.SHELL, json.dumps(config))
        self.select(BAR | {"osd"})
        self.assertEqual(config["bar"], self.config()["bar"])

    def test_shared_color_sampler_lifetime(self):
        self.select({"picker", "launcher"})
        colors = self.h / install.PALETTE / "wallpaper.py"
        self.assertTrue(colors.exists())
        self.select({"picker"})
        self.assertTrue(colors.exists())
        self.assertFalse(colors.with_name("shell.qml").exists())
        self.select(set())
        self.assertFalse(colors.exists())

    def test_standalone_sampler_hands_off_to_bar_and_back(self):
        before = self.state()
        standalone = {"resources", "notifications", "workspaces"}
        for selection, count in ((standalone, 1), (standalone | BAR, 0),
                                 (standalone, 1), ({"osd"}, 1), ({"picker"}, 0)):
            self.select(selection)
            services = list(map(ident, self.config().get("plugins", [])))
            self.assertEqual(services.count("fibly.palette"), count)
            service = self.h / ".config/omarchy/plugins/fibly.palette"
            self.assertEqual(int((service / "manifest.json").is_file()), count)
            self.assertEqual(len(list(service.glob("ui_*/wallpaper.py"))), count)
            self.assertEqual(self.select(selection).changes, {})
        self.select(set())
        self.assertEqual(before, self.state())

    def test_bar_only_removal_preserves_new_widget_and_drawer(self):
        self.select(BAR)
        current = self.config()
        extra = {"id": "other.timer", "duration": 20}
        item = {"id": "other.rules", "options": {"mode": "day"}}
        current["bar"]["layout"]["right"].append(extra)
        current["bar"]["removedWidgets"] = [{"entry": item, "region": "right", "index": 0}]
        self.write(install.SHELL, json.dumps(current))
        self.select({"resources", "workspaces"})
        bar = self.config()["bar"]
        self.assertEqual(bar["position"], "bottom")
        self.assertNotIn("fibly.indicators", json.dumps(bar))
        self.assertIn(extra, bar["layout"]["right"])
        self.assertEqual(bar["removedWidgets"], current["bar"]["removedWidgets"])
        self.select(set())
        bar = self.config()["bar"]
        self.assertNotIn("fibly.", json.dumps(bar))
        self.assertEqual(bar["removedWidgets"][0]["entry"], item)
        self.assertIn(extra, bar["layout"]["right"])

    def test_bad_shell_input_leaves_the_home_untouched(self):
        for key, bad_value in (("version", 2), ("version", True), ("bar", []),
                               ("bar", {"layout": {"left": "example.widget"}}),
                               ("bar", {"layout": {"tray": [None]}}),
                               ("plugins", "example.plugin"),
                               ("plugins", [{"title": "missing id"}])):
            config = {**deepcopy(STOCK), key: bad_value}
            self.write(install.SHELL, json.dumps(config))
            before = self.state()
            with self.subTest(key=key, value=bad_value):
                with self.assertRaises(ValueError):
                    self.select(BAR | {"notifications"})
                self.assertEqual(before, self.state())
                self.assertFalse((self.h / STATE).exists())

    def test_external_edits_survive_an_add_then_uninstall(self):
        self.select(FULL)
        current = self.config()
        current["bar"]["layout"]["right"].append({"id": "custom.action", "name": "My action"})
        current["plugins"].append({"id": "custom.service"})
        current["idle"]["lock"] = 720
        self.write(install.SHELL, json.dumps(current))
        self.select(FULL | {"media"})
        self.select(set())
        after = self.config()
        self.assertEqual(after["idle"]["lock"], 720)
        self.assertEqual(after["plugins"][-1]["id"], "custom.service")
        self.assertEqual(after["bar"]["layout"]["right"][-1]["name"], "My action")
        self.assertNotIn("fibly.", json.dumps(after))
        self.assertEqual(after["bar"]["background"], "none")

    def test_rollback_and_failed_write(self):
        first = self.state()
        self.select({"menu"})
        second = self.state()
        self.select({"menu", "bar", "launcher", "gtk"})
        for expected in (second, first):
            tx = Install(self.h)
            tx.undo()
            tx.commit(rollback=True)
            self.assertEqual(expected, self.state())
        tx = Install(self.h)
        install.plan(tx, BAR)
        original = tx.write_one
        count = 0

        def fail_once(path, target):
            nonlocal count
            count += 1
            if count == 8:
                raise OSError("simulated interruption")
            return original(path, target)
        tx.write_one = fail_once
        with self.assertRaisesRegex(OSError, "simulated"):
            tx.commit()
        self.assertEqual(first, self.state())
        self.assertEqual(Install(self.h).before["parts"], [])

    def test_config_race_is_rolled_back(self):
        tx = Install(self.h)
        install.plan(tx, BAR)
        self.write(install.SHELL, '{"version": 1, "changed": true}')
        before = self.state()
        with self.assertRaisesRegex(ValueError, "during installation"):
            tx.commit()
        self.assertEqual(before, self.state())

    def test_refuse_user_changes_and_preserve_original(self):
        path = f"{install.PALETTE}/Providers.js"
        original = self.write(path, "// local version")
        original.chmod(0o600)
        with self.assertRaisesRegex(ValueError, "edited file"):
            self.select({"launcher"})
        self.select({"launcher"}, replace=True)
        self.write(path, "// edited")
        with self.assertRaisesRegex(ValueError, "changed since"):
            Install(self.h).undo()
        with self.assertRaisesRegex(ValueError, "edited file"):
            self.select(set())
        self.select(set(), replace=True)
        self.assertEqual(original.read_text(), "// local version")
        self.assertEqual(original.stat().st_mode & 0o777, 0o600)

    def test_no_linked_parent_traversal(self):
        elsewhere = self.root / "elsewhere"
        elsewhere.mkdir()
        (self.h / ".config/quickshell").symlink_to(elsewhere)
        with self.assertRaisesRegex(ValueError, "linked directory"):
            self.select({"launcher"})
        self.assertFalse(list(elsewhere.iterdir()))

    def test_css_and_hypr_preserve_later_user_changes(self):
        css = ".config/gtk-4.0/gtk.css"
        base = '/* omarchy-glass begin */\n@import url("upstream.css");\n/* omarchy-glass end */\n'
        path = self.write(css, base)
        self.select({"gtk", "optics"})
        self.assertTrue(path.read_text().startswith(base))
        for filename, extra in ((css, "window { color: red; }\n"), (install.HYPR, "-- keep me\r\n")):
            with (self.h / filename).open("ab") as handle:
                handle.write(extra.encode())
        self.select({"gtk", "launcher"})
        self.select(set())
        self.assertEqual(path.read_text(), base + "window { color: red; }\n")
        self.assertTrue((self.h / install.HYPR).read_bytes().endswith(b"-- keep me\r\n"))
        self.assertNotIn("fibly-", (self.h / install.HYPR).read_text())

    def test_controls_need_bar(self):
        with self.assertRaisesRegex(ValueError, "controls need"):
            self.select({"controls"})
        self.assertFalse((self.h / STATE).exists())

    def test_missing_bar_uses_system_layout_and_restores_sparse_config(self):
        path = self.write(install.SHELL, '{"version":1,"idle":{"lock":222}}')
        before = path.read_bytes()
        self.select({"resources"})
        self.assertEqual(self.config()["idle"]["lock"], 222)
        self.assertEqual(self.config()["bar"]["layout"]["center"], STOCK["bar"]["layout"]["center"])
        self.select(set())
        self.assertEqual(path.read_bytes(), before)
        for broken in ('{"version":2}', '{"version":1,"bar":null}', "[]"):
            path.write_text(broken)
            with self.assertRaises(ValueError):
                self.select({"bar"})
            self.assertEqual(path.read_text(), broken)

    def test_reference_keeps_explicit_city_and_weather_settings(self):
        previous = deepcopy(STOCK)
        more = [{"id": "omarchy.elsewhen", "cities": [{"name": "Oslo", "zone": "Europe/Oslo"}]},
                {"id": "omarchy.weather", "units": "metric"}]
        previous["bar"]["layout"]["centerEnd"] = more
        self.write(install.SHELL, json.dumps(previous))
        self.select(FULL, fresh=True)
        self.assertEqual(self.config()["bar"]["layout"]["left"][2:4], more)
        self.assertFalse(self.select(FULL, fresh=True).changes)
        self.select(set())
        self.assertEqual(self.config(), previous)

    def test_removing_controls_rescues_widgets_in_their_popout(self):
        self.select(BAR)
        config = self.config()
        layout = config["bar"]["layout"]
        layout["right"].remove("omarchy.tray")
        layout["tray"].append({"id": "custom.count", "digits": 4, "popout": "controls"})
        config["bar"]["removedWidgets"] = [
            {"entry": {"id": "custom.note"}, "region": "quick", "index": 0},
            {"entry": {"id": "omarchy.tray"}, "region": "right", "index": 0}
        ]
        self.write(install.SHELL, json.dumps(config))
        self.select(BAR - {"controls"})
        updated = self.config()["bar"]
        self.assertEqual(updated["layout"]["tray"], [{"id": "custom.count", "digits": 4}])
        self.assertEqual(updated["removedWidgets"][0]["region"], "tray")
        self.assertIn("omarchy.tray", list(map(ident, updated["layout"]["right"])))
        self.assertNotIn("fibly.indicators", json.dumps(updated))
        self.select(set())
        self.assertNotIn("fibly.", json.dumps(self.config()))
        self.assertIn("custom.count", json.dumps(self.config()))

    def test_nested_indicator_settings_are_kept(self):
        item = {"id": "Dnd", "custom": "local"}
        custom = deepcopy(STOCK)
        custom["bar"]["layout"]["centerBegin"] = [{"id": "omarchy.indicators", "items": [item, "Dnd"]}]
        self.write(install.SHELL, json.dumps(custom))
        self.select(BAR)
        self.assertEqual([r["items"] for r in self.config()["bar"]["layout"]["tray"]], [[item]])

    def test_service_edit_keeps_prior_builtin_and_new_unrelated_plugin(self):
        custom = deepcopy(STOCK)
        custom["disabledPlugins"] = ["omarchy.osd"]
        custom["plugins"].insert(0, {"id": "omarchy.notifications", "ttl": 3000})
        self.write(install.SHELL, json.dumps(custom))
        self.select({"notifications", "osd", "menu"})
        current = self.config()
        self.assertIn({"id": "fibly.notifications", "ttl": 3000}, current["plugins"])
        new = {"id": "example.events", "active": True}
        current["plugins"].append(new)
        self.write(install.SHELL, json.dumps(current))
        self.select({"menu"})
        self.assertEqual(self.config()["plugins"][0], custom["plugins"][0])
        self.select(set())
        self.assertEqual(self.config()["plugins"], custom["plugins"] + [new])
        self.assertEqual(self.config()["disabledPlugins"], ["omarchy.osd"])

    def test_retired_directories_are_not_removed_twice(self):
        self.select({"picker"})
        self.select(set())
        recreated = self.h / install.PALETTE
        recreated.mkdir(parents=True)
        self.select({"theme"})
        self.assertTrue(recreated.is_dir())

    def test_revision_and_undo_after_widget_only_update(self):
        import shutil
        src = self.root / "copy"
        for path in ("plugins/fibly.resources", "plugins/fibly.palette", "common"):
            shutil.copytree(install.SOURCE / path, src / path)
        manifest = self.h / ".config/omarchy/plugins/fibly.resources/manifest.json"

        def revision():
            rel = json.loads(manifest.read_bytes())["entryPoints"]["barWidget"]
            path = manifest.parent / rel
            self.assertTrue(path.is_file())
            self.assertRegex(rel, "^ui_[0-9a-f]{16}/")
            return path.parent

        with mock.patch.object(install, "SOURCE", src):
            self.select({"resources"})
            first = revision()
            component = src / "plugins/fibly.resources/Metrics.js"
            component.write_text(component.read_text() + "\n// New revision\n")
            self.select({"resources"})
            second = revision()
            self.assertNotEqual(first, second)
            self.assertFalse(first.exists())
            tx = Install(self.h)
            tx.undo()
            tx.commit(rollback=True)
            self.assertEqual(revision(), first)
            self.assertFalse(second.exists())

    def test_shared_overlay_is_in_each_independent_revision(self):
        for part, plugin in (("osd", "osd"), ("picker", "image-picker")):
            self.select({part})
            folder = self.h / ".config/omarchy/plugins" / ("fibly." + plugin)
            [overlay] = folder.glob("ui_*/GlassOverlay.qml")
            self.assertEqual(overlay.read_bytes(), (install.SOURCE / "common/GlassOverlay.qml").read_bytes())
            self.select(set())


class LayoutMatrix(unittest.TestCase):
    """Exercise all valid plugin subsets without a shell or a filesystem."""

    def check_layout(self, cfg, chosen):
        layout.validate(cfg)
        expected = {layout.widget(name) for name in chosen}
        if "bar" not in chosen and chosen & layout.COLOR_READERS:
            expected.add(layout.COLOR_SERVICE)
        services = list(map(ident, cfg.get("plugins", [])))
        bar = cfg["bar"]
        groups = bar["layout"]
        entries = [ident(item) for key in layout.SECTIONS for item in groups.get(key, [])]
        installed = set(entries + services + [bar.get("id", "")])
        self.assertEqual({key for key in installed if key.startswith("fibly.")}, expected)
        self.assertEqual(services.count("other.clock"), 1)
        self.assertEqual(len(services), len(set(services)))
        disabled = cfg.get("disabledPlugins", [])
        self.assertTrue(expected.isdisjoint(disabled))
        for key in chosen & layout.SERVICES:
            self.assertIn(layout.widget(key), services)
            self.assertIn(layout.original(key), disabled)
            self.assertNotIn(layout.original(key), services)
        for key in chosen & layout.WIDGETS.keys():
            self.assertEqual(entries.count(layout.widget(key)), 1)
        if "resources" in chosen:
            section, index = layout.location(groups, "omarchy.power")
            self.assertGreater(index, 0)
            self.assertEqual(ident(groups[section][index - 1]), "fibly.resources")
        if "controls" in chosen:
            controls = [item for item in groups.get("tray", [])
                        if ident(item) == "fibly.indicators" and item.get("popout") == "controls"]
            self.assertEqual(len(controls), len(CONTROLS))

    def test_every_plugin_subset_and_single_removal(self):
        original = deepcopy(STOCK)
        for count in range(len(PLUGINS) + 1):
            for selection in combinations(PLUGINS, count):
                parts = set(selection)
                if "controls" in parts and "bar" not in parts:
                    continue
                for fresh in ([False, True] if "bar" in parts else [False]):
                    with self.subTest(selected=selection, reference=fresh):
                        cfg = merge(original, original, original, set(), parts, fresh)
                        self.check_layout(cfg, parts)
                        self.assertEqual(merge(cfg, original, cfg, parts, parts), cfg)
                        self.assertEqual(merge(cfg, original, cfg, parts, set()), STOCK)
                        for part in selection:
                            if part == "bar" and "controls" in parts:
                                continue
                            remaining = parts - {part}
                            reduced = merge(cfg, original, cfg, parts, remaining)
                            self.check_layout(reduced, remaining)
                            self.assertEqual(merge(reduced, original, reduced, remaining, set()), STOCK, part)
                        self.assertEqual(original, STOCK)


if __name__ == "__main__":
    unittest.main()
