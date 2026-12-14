#!/usr/bin/env python3
"""Materialise localized Fastlane inputs and the native artwork renderer's data."""
import json, os, sys, struct
from pathlib import Path
from localize import read

def listings():
    languages = read("Locales/ui.psv")
    rows = read("Locales/store.psv")
    rows["en-US"] = rows["en-GB"]
    for locale, row in rows.items():
        ui = languages[row["ui"]]
        body = "\n\n".join([row["headline"], row["detail"], row["second"], row["extra"],
                           "macOS   ·   A, AAAA\nCloudflare + Google   ·   A, AAAA, CNAME, MX, TXT, NS, SRV, CAA, SOA", ui["policy"]])
        fields = {"name":"DNS Refresh", "subtitle":row["subtitle"], "description":body,
                  "keywords":row["keywords"], "promotional_text":row["detail"]}
        for name, limit in {"name":30,"subtitle":30,"keywords":100,"description":4000,"promotional_text":170}.items():
            value = fields[name]
            if len(value.encode() if name == "keywords" else value) > limit:
                sys.exit(f"{locale} {name} too long")
        yield locale, dict(ui=ui, **{k:v for k,v in row.items() if k != 'ui'}), fields

def verify_image(path):
    data = path.read_bytes()
    if data[:8] != b'\x89PNG\r\n\x1a\n' or struct.unpack(">II",data[16:24]) != (2880,1800) or data[25] != 2:
        sys.exit(f"Invalid Mac screenshot {path}")

if __name__ == "__main__":
    root = Path("build/listing")
    root.mkdir(exist_ok=True,parents=True)
    render = {}
    preview = ["# DNS Refresh · App Store", "", "Aus `Locales/store.psv` und `Locales/ui.psv` generiert. Änderungen mit `python3 scripts/listing.py` übernehmen."]
    for locale, row, fields in listings():
        render[locale] = row
        preview.extend(["", "## " + locale, "", "**" + fields["subtitle"] + "**", "", fields["description"].replace("AAAA\nCloudflare", "AAAA\n\nCloudflare"), "", "`" + fields["keywords"] + "`"])
        target = root/"metadata"/locale
        target.mkdir(exist_ok=True,parents=True)
        for key in ["support_url","privacy_url","marketing_url"]:
            if os.environ.get(key.upper()):
                fields[key] = os.environ[key.upper()]
        for key,value in fields.items():
            (target/(key+".txt")).write_text(value+"\n", encoding="utf-8")
        if "--check" in sys.argv:
            for index in ("01","02"):
                verify_image(Path("Marketing/screenshots")/locale/(index+".png"))
    copy = Path("Marketing/Store.md")
    text = "\n".join(preview) + "\n"
    if "--check" in sys.argv:
        if copy.read_text() != text: sys.exit("Run python3 scripts/listing.py to update the listing preview")
    else:
        copy.write_text(text)
    (root/"artwork.json").write_text(json.dumps(render,ensure_ascii=False))
    print(f"{len(render)} product pages")
