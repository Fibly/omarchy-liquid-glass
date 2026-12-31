"""Release tree checks also work in the downloaded source archive without Git."""
from html.parser import HTMLParser
import json
from pathlib import Path
import re
import sys
import tempfile
import tomllib
import unittest
from unittest import mock
from urllib.parse import unquote, urlsplit
from xml.etree import ElementTree

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
import install
from host_fixture import native_view
from transaction import Install

EXCLUDED = {".git", "__pycache__", ".cache", "node_modules"}
BINARY = {".png", ".jpg", ".webp", ".qsb"}


def sources():
    return sorted(p for p in ROOT.rglob("*")
                  if not EXCLUDED.intersection(p.relative_to(ROOT).parts) and (p.is_file() or p.is_symlink()))


class BundledFiles(HTMLParser):
    def __init__(self):
        super().__init__()
        self.refs = []

    def handle_starttag(self, tag, attributes):
        for name, value in attributes:
            if name in ("src", "href", "poster") and value:
                self.refs.append(value)


class Release(unittest.TestCase):
    def setUp(self):
        host = tempfile.TemporaryDirectory()
        self.addCleanup(host.cleanup)
        self.system = Path(host.name)
        self.native = native_view(self.system)
        patch = mock.patch.object(install, "SYSTEM", self.system)
        patch.start()
        self.addCleanup(patch.stop)

    def test_every_plugin_can_be_packaged_on_its_own(self):
        expected = {install.widget(key) for key in install.PLUGINS} | {install.COLOR_SERVICE}
        folder = install.SOURCE / "plugins"
        self.assertEqual({p.name for p in folder.iterdir() if p.is_dir()}, expected)
        used = set()
        with tempfile.TemporaryDirectory() as home:
            tx = Install(home)
            for name in sorted(expected):
                with self.subTest(plugin=name):
                    source = "manifest.json.in" if name == "fibly.lock" else "manifest.json"
                    raw = json.loads((folder / name / source).read_bytes())
                    self.assertEqual(raw["schemaVersion"], 1)
                    self.assertEqual(raw["id"], name)
                    kinds = {"barWidget" if k == "bar-widget" else k for k in raw["kinds"]}
                    self.assertEqual(kinds, set(raw["entryPoints"]))
                    payload = install.plugin_files(tx, name)
                    prefix = ".config/omarchy/plugins/" + name + "/"
                    packed = json.loads(tx.data(payload[prefix + "manifest.json"]))
                    # Check all directories, including lazily loaded controls.
                    modules = {}
                    for path, spec in payload.items():
                        if path.endswith(".qml"):
                            native = install.lockscreen.NATIVE.get(Path(path).name)
                            if name == "fibly.lock" and native:
                                self.assertEqual(tx.data(spec), (self.native / native).read_bytes())
                            else:
                                self.assertNotRegex(tx.data(spec), rb"(?m)^import QtQuick[ \t]*$")
                            directory = Path(path).parent
                            modules.setdefault(directory, set()).add(Path(path).name)
                    for directory, files in modules.items():
                        declarations = tx.data(payload[str(directory / "qmldir")]).decode().splitlines()
                        self.assertCountEqual(declarations, [f"{Path(f).stem} 1.0 {f}" for f in files])
                    for entry in packed["entryPoints"].values():
                        self.assertRegex(entry, r"^ui_[a-f0-9]{16}/[\w/]+\.qml$")
                        self.assertIn(prefix + entry, payload)
                    for kind, target in raw["entryPoints"].items():
                        original = (folder / name / target).read_bytes()
                        self.assertEqual(tx.data(payload[prefix + packed["entryPoints"][kind]]), original)
                    for asset, plugins in install.SHARED_TYPES.items():
                        if name in plugins:
                            [path] = [path for path in payload if path.endswith("/" + asset)]
                            self.assertEqual(tx.data(payload[path]), (install.SOURCE / "common" / asset).read_bytes())
                            used.add(asset)
            self.assertEqual(used, set(install.SHARED_TYPES))
            self.assertEqual(list(Path(home).iterdir()), [])

    def test_discovery_lists_only_installed_modules(self):
        bar, sampler = "fibly.bar", install.COLOR_SERVICE
        all_plugins = {install.widget(part) for part in install.PLUGINS}
        with tempfile.TemporaryDirectory() as home:
            tx = Install(home)
            for selected, host in ((all_plugins, bar), ({bar}, bar),
                                   ({bar, "fibly.osd"}, bar),
                                   ({sampler, "fibly.menu", "fibly.resources"}, sampler),
                                   ({"fibly.image-picker"}, None)):
                with self.subTest(selected=sorted(selected)):
                    payload = install.plugin_set(tx, selected)
                    paths = {str(Path(p).relative_to(".config/omarchy/plugins")): v
                             for p, v in payload.items()}
                    self.assertEqual({p.split("/")[0] for p in paths}, selected)
                    indexes = [p for p in paths if p.endswith("/ShellImports.qml")]
                    if not host or len(selected) == 1:
                        self.assertFalse(indexes)
                        continue
                    [index] = indexes
                    self.assertTrue(index.startswith(host + "/"))
                    source = tx.data(paths[index]).decode()
                    registered = re.findall(r'^import "\.\./\.\./([^"]+)" as GlassModule\d+$', source, re.M)
                    expected = [p.removesuffix("/qmldir") for p in paths
                                if p.endswith("/qmldir") and not p.startswith(host + "/")]
                    self.assertCountEqual(registered, expected)
                    self.assertEqual(list(paths)[-1], host + "/manifest.json")
            self.assertEqual(list(Path(home).iterdir()), [])

    def test_component_choices_and_presets(self):
        self.assertFalse((ROOT / "components" / "icons").exists())
        with self.assertRaisesRegex(ValueError, "Unknown selection"):
            install.parse_list("launcher,icons")
        self.assertEqual(set(install.PLUGINS) | {"theme", "launcher", "gtk", "optics", "files"},
                         set(install.DESCRIPTIONS))
        self.assertEqual(set(install.DESCRIPTIONS) - install.PRESETS["full"],
                         {"media", "proton-pass", "sidecast", "files", "lock"})
        for group in install.PRESETS.values():
            self.assertLessEqual(group, set(install.DESCRIPTIONS))
            if "controls" in group:
                self.assertIn("bar", group)
        for name in install.DESCRIPTIONS:
            self.assertIn("`" + name + "`", (ROOT / "docs/INSTALL.md").read_text())

    def test_sources_are_portable_and_parseable(self):
        for path in sources():
            with self.subTest(path=path.relative_to(ROOT)):
                self.assertFalse(path.is_symlink())
                self.assertGreater(path.stat().st_size, 0)
                if path.suffix in BINARY:
                    continue
                data = path.read_text(encoding="utf-8")
                self.assertNotIn("\0", data)
                self.assertNotRegex(data, r"/(?:home|Users)/[\w.-]+/")
                self.assertNotRegex(data, r"/run/user/[0-9]{3,}/")
                if path.suffix == ".py":
                    compile(data, str(path), "exec")
                if path.suffix == ".json":
                    json.loads(data)
                if path.suffix == ".toml":
                    tomllib.loads(data)
                if path.suffix == ".svg":
                    self.assertTrue(ElementTree.fromstring(data).tag.endswith("svg"))
                if path.suffix == ".frag":
                    self.assertTrue(path.with_suffix(".frag.qsb").is_file())

    def test_bundled_reference_and_documentation_links(self):
        for path in sources():
            if path.suffix not in {".md", ".html"}:
                continue
            data = path.read_text()
            if path.suffix == ".md":
                # A code sample has paths relative to its example app.
                data = re.sub(r"^`{3}.*?^`{3}", "", data, flags=re.M | re.S)
            parser = BundledFiles()
            parser.feed(data)
            links = parser.refs
            if path.suffix == ".md":
                links += re.findall(r"\]\(([^)\s]+)\)", data)
            for ref in links:
                with self.subTest(doc=path.relative_to(ROOT), href=ref[:90]):
                    url = urlsplit(ref)
                    if url.scheme or url.netloc:
                        if path.suffix == ".html":
                            self.assertIn(url.scheme, ("data", "blob"))
                        continue
                    target = (path.parent / unquote(url.path)).resolve() if url.path else path
                    self.assertTrue(target.is_relative_to(ROOT))
                    self.assertTrue(target.exists(), f"Missing target {target}")
                    if target.suffix == ".md" and url.fragment:
                        titles = re.findall(r"^#+ (.+)$", target.read_text(), re.M)
                        self.assertIn(url.fragment, [s.lower().replace(" ", "-") for s in titles])

    def test_public_kit_matches_installation_and_guide(self):
        library = ROOT / "library"
        web = library / "web"
        tokens = json.loads((library / "tokens.json").read_text())
        manifest = json.loads((web / "package.json").read_text())
        self.assertEqual(manifest["version"], tokens["version"])
        self.assertEqual(manifest["license"], tokens["license"])
        self.assertEqual((web / "LICENSE").read_bytes(), (ROOT / "LICENSE").read_bytes())
        self.assertTrue({manifest["main"], manifest["types"], "glass.css", "tokens.css",
                         "lens.js", "lens.d.ts", "LICENSE"} <= set(manifest["files"]))
        for name in manifest["files"]:
            self.assertTrue((web / name).is_file(), name)
        values = tokens["tokens"]
        roles = {group + key[:1].upper() + key[1:] for group, items in values.items() for key in items}
        for page in list((ROOT / "docs").glob("*.md")) + list((ROOT / "prompts").glob("*.md")):
            for role in re.findall(r"\bFG\.Tokens\.(\w+)", page.read_text()):
                self.assertIn(role, roles, page)
        style = tomllib.loads((ROOT / "shell.toml").read_text())["lock"]
        self.assertEqual(style["background-alpha"], values["alpha"]["lockFallback"])
        self.assertEqual(style["text"], values["color"]["text"])
        self.assertGreater(style["background-alpha"], values["alpha"]["field"])
        self.assertLess(style["background-alpha"], values["alpha"]["sensitive"])
        self.assertIn("## " + manifest["version"], (ROOT / "CHANGELOG.md").read_text())

    def test_theme_assets_are_ready(self):
        preview = (ROOT / "preview.png").read_bytes()
        self.assertEqual(preview[:8], b"\x89PNG\r\n\x1a\n")
        size = [int.from_bytes(preview[p:p+4], "big") for p in (16, 20)]
        self.assertEqual(size[0] * 9, size[1] * 16)
        self.assertGreaterEqual(size[0], 1280)
        for name in ("1-first-light.jpg", "2-aurora-ribbons.jpg"):
            content = (ROOT / "backgrounds" / name).read_bytes()
            self.assertEqual(content[:2], b"\xff\xd8")
        for name in ("editor", "drawer", "launcher", "wallpapers", "reference", "files", "lock", "spacing", "lens"):
            self.assertEqual((ROOT / "docs/images" / (name + ".webp")).read_bytes()[8:12], b"WEBP")


if __name__ == "__main__":
    unittest.main()
