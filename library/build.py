"""Rebuild the CSS, QML singleton and portable reference with the Python standard library."""
from pathlib import Path
import argparse
import json
import math
import re
import sys

ROOT = Path(__file__).resolve().parent
SOURCE = ROOT / "tokens.json"
WARNING = "Generated from library/tokens.json by library/build.py. MIT © 2026 Fibly."


def css_name(name):
    return re.sub("[A-Z]", lambda m: "-" + m[0].lower(), name)


def encode(unit, value):
    if unit == "family":
        assert isinstance(value, str) and re.fullmatch(r"[a-zA-Z ]+", value)
        return "string", json.dumps(value), json.dumps(value)
    if unit == "sRGB":
        assert re.fullmatch(r"#[\da-fA-F]{6}", value)
        return "color", json.dumps(value), value
    if unit == "cubic-bezier":
        assert len(value) == 4 and all(0 <= n <= 1 for n in value)
        return "var", json.dumps(value + [1, 1]), "cubic-bezier(" + ", ".join(map(str, value)) + ")"
    assert unit in {"number", "ratio", "px", "ms"}
    assert type(value) in {int, float} and math.isfinite(value) and value >= 0
    assert unit != "ratio" or value <= 1
    return ("int" if type(value) is int else "real", str(value),
            str(value) + (unit if unit in {"px", "ms"} else ""))


def exports(data):
    css = ["/* " + WARNING + " */", ":root {"]
    qml = ["// " + WARNING, "pragma Singleton", "import QtQuick", "", "QtObject {"]
    assert set(data["units"]) == set(data["tokens"])
    for section, tokens in data["tokens"].items():
        for name, value in tokens.items():
            assert re.fullmatch(r"[a-z][a-zA-Z0-9]*", name)
            t, q, c = encode(data["units"][section], value)
            key = section + name[0].upper() + name[1:]
            css.append(f"  --fg-{css_name(key)}: {c};")
            qml.append(f"    readonly property {t} {key}: {q}")
    return ["\n".join(lines + ["}", ""]) for lines in (css, qml)]


def read(path):
    return (ROOT / path).read_text(encoding="utf-8")


def compile_assets():
    data = json.loads(read("tokens.json"))
    css, qml = exports(data)
    yield ROOT / "web/tokens.css", css
    yield ROOT / "qml/Tokens.qml", qml
    page = read("reference/template.html")
    for entry, content in {
        "TOKENS_CSS": css,
        "KIT_CSS": read("web/glass.css"),
        "SITE_CSS": read("reference/style.css"),
        "TOKENS": json.dumps(data, ensure_ascii=False, separators=(",", ":")).replace("<", "\\u003c"),
        "KIT_JS": read("web/glass.js"),
        "ART": read("reference/art.js"),
        "SITE_JS": read("reference/demo.js")
    }.items():
        marker = "/*@" + entry + "*/"
        if page.count(marker) != 1:
            raise ValueError(f"Expected one {marker} marker")
        page = page.replace(marker, content.rstrip())
    yield ROOT.parent / "examples/index.html", page


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Fail if a generated file is missing or stale")
    args = parser.parse_args()
    stale = []
    for path, content in list(compile_assets()):
        label = path.relative_to(ROOT.parent)
        if args.check:
            if not path.is_file() or path.read_bytes() != content.encode("utf-8"):
                stale.append(str(label))
        else:
            path.write_bytes(content.encode("utf-8"))
            print("Wrote", label)
    if stale:
        sys.exit("Regenerate with python3 library/build.py\n" + "\n".join(stale))
    if args.check:
        print("CSS, QML and offline reference are current.")


if __name__ == "__main__":
    main()
