#!/usr/bin/env python3
"""Check an actual release bundle or archive before packaging it."""
import pathlib, plistlib, subprocess, sys
from localize import read

app = pathlib.Path(sys.argv[1])
signed = "--distribution" in sys.argv
def require(flag, message):
    if not flag: raise SystemExit(message)
info = plistlib.loads((app/"Contents/Info.plist").read_bytes())
require(info["CFBundleIdentifier"] == "dev.sushi.dns", "Wrong bundle identifier")
if signed:
    require(info.get("PrivacyURL", "").startswith("https://"), "Missing privacy policy")
    require((app/"Contents/embedded.provisionprofile").exists(), "Missing profile")
subprocess.run(["codesign","--verify","--strict","--deep",str(app)],check=True)
raw = subprocess.check_output(["codesign","-d","--entitlements","-","--xml",str(app)])
ent = plistlib.loads(raw)
require(ent.get("com.apple.security.app-sandbox") and ent.get("com.apple.security.network.client"), "Missing sandbox or network entitlement")
require(not ent.get("com.apple.security.get-task-allow"), "Distribution cannot allow debugging")
binary = (app/"Contents/MacOS"/info["CFBundleExecutable"]).read_bytes()
for token in [b"administrator privileges", b"/usr/bin/osascript", b"/usr/bin/killall", b"/usr/bin/dig", b"/usr/sbin/scutil"]:
    require(token not in binary, "Privileged or shell code in store target")
resources = app/"Contents/Resources"
plistlib.loads((resources/"PrivacyInfo.xcprivacy").read_bytes())
ui = read("Locales/ui.psv")
for lang,row in ui.items():
    path = resources/(lang+".lproj")/"Localizable.strings"
    compiled = plistlib.loads(subprocess.check_output(["plutil","-convert","xml1","-o","-",str(path)]))
    require(compiled == row, f"Translations differ: {lang}")
print(info["CFBundleIdentifier"], info["CFBundleShortVersionString"], len(ui), "locales OK")
