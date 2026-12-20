#!/usr/bin/env python3
"""TU0.03: check that every file named in design/sip2/screens.json and art/manifest.json exists.

Usage: python3 -I scripts/check_pack.py [repo root]
Exits 1 if anything is missing.
"""
import json, os, sys

root = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), ".."))
pack = os.path.join(root, "design", "sip2")
missing, seen = [], 0

def need(rel):
    global seen
    seen += 1
    if not os.path.isfile(os.path.join(pack, rel)):
        missing.append(rel)

def walk(node):
    """Every string value that looks like a pack file path is checked."""
    if isinstance(node, dict):
        for v in node.values(): walk(v)
    elif isinstance(node, list):
        for v in node: walk(v)
    elif isinstance(node, str) and node.lower().endswith((".png", ".svg", ".jpg", ".txt")) and "/" in node:
        need(node)

screens = json.load(open(os.path.join(pack, "screens.json")))
walk(screens)
manifest = json.load(open(os.path.join(pack, "art", "manifest.json")))
walk(manifest)

counts = {k: len(v) for k, v in screens.items() if isinstance(v, list)}
print(f"pack: {pack}")
print(f"screens.json lists: {counts}")
print(f"art manifest groups: { {k: len(v) for k, v in manifest.items() if isinstance(v, dict)} }")
print(f"files referenced: {seen}, missing: {len(missing)}")
for m in missing: print("MISSING", m)
sys.exit(1 if missing else 0)
