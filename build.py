#!/usr/bin/env python3
"""Build the installable .zpm from QOC-KbLogin.szpm and the files under src/."""
import base64, json, pathlib

root = pathlib.Path(__file__).parent
pkg = json.loads((root / "QOC-KbLogin.szpm").read_text())
for f in pkg["files"]:
    f["encode"] = "base64"
    f["content"] = base64.b64encode((root / "src" / f["location"]).read_bytes()).decode()

out = root / f"{pkg['name']}-{pkg['version']}.zpm"
out.write_text(json.dumps(pkg, indent=2) + "\n")

# self-check: what Zammad will decode matches the source
for f in json.loads(out.read_text())["files"]:
    assert base64.b64decode(f["content"]) == (root / "src" / f["location"]).read_bytes()
print(out.name)
