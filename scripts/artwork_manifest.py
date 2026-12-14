"""Track the source and output of each screenshot pair independently."""
import hashlib
import json
import sys
from pathlib import Path
from listing import listings, verify_image

def digest(data):
    return hashlib.sha256(data).hexdigest()

if __name__ == "__main__":
    path = Path("Marketing/manifest.json")
    manifest = json.loads(path.read_text()) if path.exists() else {}
    update = "--update" in sys.argv
    selection = set(sys.argv[2:]) if update else set()
    pages = list(listings())
    locales = {key for key, _, _ in pages}
    if not selection <= locales:
        sys.exit(f"Unknown locales: {selection - locales}")
    files = ["Marketing/Render.swift", "Store/Dashboard.swift", "App/Assets.xcassets/AppIcon.appiconset/icon_256x256.png"]
    base = b"".join(Path(file).read_bytes() for file in files)
    stale = []
    for key, row, _ in pages:
        if selection and key not in selection: continue
        fields = {k:row[k] for k in ("headline", "subtitle", "second")}
        fields["ui"] = {k:row["ui"][k] for k in ("check","compare","copy","privacy","match")}
        state = {"sources":digest(base + json.dumps(fields,sort_keys=True).encode())}
        for index in ("01","02"):
            image = Path("Marketing/screenshots")/key/(index+".png")
            verify_image(image)
            state[index] = digest(image.read_bytes())
        if update: manifest[key] = state
        if state != manifest.get(key): stale.append(key)
    if update:
        path.write_text(json.dumps(manifest,indent=2,sort_keys=True)+"\n")
    else:
        if stale: sys.exit("Run scripts/marketing.sh " + " ".join(stale))
        expected = {f"{lang}/{i}.png" for lang in locales for i in ("01","02")}
        root = Path("Marketing/screenshots")
        if set(manifest) != locales or {str(p.relative_to(root)) for p in root.rglob("*.png")} != expected:
            sys.exit("Unexpected screenshots or manifest locales")
        print(f"{len(locales)*2} screenshots match the current artwork inputs")
