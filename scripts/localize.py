#!/usr/bin/env python3
"""Build a manual Xcode string catalog from reviewed, diffable locale rows."""
import csv, json, sys
from pathlib import Path

def read(path):
    with open(path, encoding="utf-8") as f:
        rows = list(csv.DictReader(f, delimiter="|", quoting=csv.QUOTE_NONE))
    seen = set()
    for row in rows:
        locale = row["locale"]
        if not locale or locale in seen or None in row or not all(row.values()):
            raise ValueError(f"{path}: invalid or duplicate row for {locale}")
        seen.add(locale)
    return {row.pop("locale"): row for row in rows}

def catalog():
    ui = read("Locales/ui.psv")
    strings = {}
    for key in ui['en']:
        strings[key] = {"extractionState": "manual", "localizations": {
            lang: {"stringUnit": {"state": "translated", "value": row[key]}} for lang, row in ui.items()
        }}
    return json.dumps({"sourceLanguage": "de", "strings": strings, "version": "1.0"}, ensure_ascii=False, indent=2)+"\n"

if __name__ == "__main__":
    path = Path("Store/Localizable.xcstrings")
    if "--check" in sys.argv:
        if path.read_text() != catalog(): sys.exit("Run python3 scripts/localize.py")
    else:
        path.write_text(catalog())
