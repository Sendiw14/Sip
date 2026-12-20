#!/usr/bin/env python3
"""Route A of D-22: copy every SVG listed in design/sip2/art/manifest.json into the app's
asset catalog as a single-scale image set with vector data preserved.

Image names: "<species>.<layer>" for species layers, "<name>" for scenery and whole species.
Re-run after the manifest changes. Usage: python3 -I scripts/import_art.py
"""
import json, os, shutil

root = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
pack = os.path.join(root, "design", "sip2")
out = os.path.join(root, "App", "Resources", "Assets.xcassets", "Sip2Art")
manifest = json.load(open(os.path.join(pack, "art", "manifest.json")))

shutil.rmtree(out, ignore_errors=True)
os.makedirs(out)
json.dump({"info": {"author": "xcode", "version": 1}}, open(os.path.join(out, "Contents.json"), "w"), indent=2)

def add(name, rel):
    folder = os.path.join(out, name + ".imageset")
    os.makedirs(folder)
    filename = os.path.basename(rel)
    shutil.copy(os.path.join(pack, rel), os.path.join(folder, filename))
    json.dump({
        "images": [{"filename": filename, "idiom": "universal"}],
        "info": {"author": "xcode", "version": 1},
        "properties": {"preserves-vector-representation": True, "template-rendering-intent": "original"},
    }, open(os.path.join(folder, "Contents.json"), "w"), indent=2)

count = 0
for name, s in manifest["species"].items():
    add(name, s["file"]); count += 1
    for layer, rel in zip(s.get("layers", []), s.get("layerFiles", [])):
        add(f"{name}.{layer}", rel); count += 1
for name, s in manifest["scenery"].items():
    add(name, s["file"]); count += 1
print(f"{count} image sets written to {os.path.relpath(out, root)}")
