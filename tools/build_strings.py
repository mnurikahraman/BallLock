"""Writes App/Resources/Localizable.xcstrings and InfoPlist.xcstrings from tools/strings_table.py
and checks the catalog against the Swift sources:

- every catalog key must appear as a string literal in App/ (else it is stale or mistyped),
- every user-facing literal in App/ should have a catalog key (printed for review).

Usage: python tools/build_strings.py
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
from strings_table import INFO_PLIST, LANGS, PLURALS, T  # noqa: E402

RES = ROOT / "App" / "Resources"


def unit(value: str) -> dict:
    return {"stringUnit": {"state": "translated", "value": value}}


def catalog() -> dict:
    strings = {}
    for key, values in T.items():
        assert len(values) == len(LANGS), key
        strings[key] = {"localizations": {lang: unit(v) for lang, v in zip(LANGS, values)}}
    for key, per_lang in PLURALS.items():
        locs = {}
        for lang in LANGS:
            one, other = per_lang[lang]
            forms = {"other": unit(other)}
            if one:
                forms["one"] = unit(one)
            locs[lang] = {"variations": {"plural": forms}}
        strings[key] = {"localizations": locs}
    return {"sourceLanguage": "tr", "strings": dict(sorted(strings.items())), "version": "1.0"}


def info_catalog() -> dict:
    strings = {}
    for key, per_lang in INFO_PLIST.items():
        strings[key] = {"extractionState": "manual", "localizations": {lang: unit(v) for lang, v in per_lang.items()}}
    return {"sourceLanguage": "tr", "strings": strings, "version": "1.0"}


def write(path: pathlib.Path, data: dict) -> None:
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\n")
    print(f"wrote {path.relative_to(ROOT)} ({len(data['strings'])} keys)")


def check() -> int:
    source = "\n".join(p.read_text(encoding="utf-8") for p in (ROOT / "App").rglob("*.swift"))
    # Debug-only sample data is not user-facing.
    literals = set(re.findall(r'"((?:[^"\\]|\\.)*)"', source))
    keys = list(T) + list(PLURALS)
    problems = 0
    for key in keys:
        pattern = "^" + re.escape(key).replace(re.escape("%lld"), r"\\\(.+?\)").replace(re.escape("%@"), r"\\\(.+?\)") + "$"
        if not any(re.match(pattern, lit) for lit in literals):
            print(f"STALE KEY (no literal in App/): {key!r}")
            problems += 1
    turkish = re.compile(r"[a-zA-ZçğıöşüÇĞİÖŞÜ]{2,}")
    covered = []
    for key in keys:
        covered.append(re.compile("^" + re.escape(key).replace(re.escape("%lld"), r"\\\(.+?\)").replace(re.escape("%@"), r"\\\(.+?\)") + "$"))
    for lit in sorted(literals):
        if not turkish.search(lit) or any(c.match(lit) for c in covered):
            continue
        print(f"review (no key): {lit!r}")
    return problems


if __name__ == "__main__":
    write(RES / "Localizable.xcstrings", catalog())
    write(RES / "InfoPlist.xcstrings", info_catalog())
    sys.exit(1 if check() else 0)
