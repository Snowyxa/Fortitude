"""Writes altstore/source.json so AltStore can find new versions of Fortitude."""
import argparse, datetime, json, os

p = argparse.ArgumentParser()
p.add_argument("--repo", required=True)        # e.g. axlpinson/fortitude
p.add_argument("--version", required=True)     # e.g. 1.0.12
p.add_argument("--build", required=True)       # e.g. 12
p.add_argument("--ipa", required=True)
p.add_argument("--notes", default="")
a = p.parse_args()

owner, name = a.repo.split("/")
raw = f"https://raw.githubusercontent.com/{a.repo}/main"
download = f"https://github.com/{a.repo}/releases/download/v{a.version}/Fortitude.ipa"
size = os.path.getsize(a.ipa)
date = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
notes = a.notes.splitlines()[0][:200] if a.notes else ""

path = os.path.join(os.path.dirname(__file__), "source.json")
old_versions = []
if os.path.exists(path):
    try:
        old_versions = json.load(open(path))["apps"][0].get("versions", [])
    except Exception:
        old_versions = []

new_version = {
    "version": a.version,
    "buildVersion": a.build,
    "date": date,
    "localizedDescription": notes,
    "downloadURL": download,
    "size": size,
    "minOSVersion": "17.0",
}
versions = [new_version] + [v for v in old_versions if v.get("version") != a.version][:9]

source = {
    "name": "Fortitude",
    "subtitle": "My training app",
    "identifier": f"io.github.{owner.lower()}.{name.lower()}",
    "sourceURL": f"{raw}/altstore/source.json",
    "iconURL": f"{raw}/altstore/icon.png",
    "tintColor": "#F0F0F0",
    "apps": [{
        "name": "Fortitude",
        "bundleIdentifier": "app.fortitude.personal.k7q2",
        "developerName": owner,
        "subtitle": "Train around tennis. Stay healthy.",
        "localizedDescription": "Weekly plan, workout logging, calisthenics progressions, body weight and an injury coach.",
        "iconURL": f"{raw}/altstore/icon.png",
        "tintColor": "#F0F0F0",
        "versions": versions,
        # older AltStore versions read these:
        "version": a.version,
        "versionDate": date,
        "versionDescription": notes,
        "downloadURL": download,
        "size": size,
    }],
    "news": [],
}
json.dump(source, open(path, "w"), indent=2)
print("wrote", path, a.version, size, "bytes")
