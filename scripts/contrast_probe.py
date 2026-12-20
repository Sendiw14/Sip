#!/usr/bin/env python3
"""Measures text contrast on screenshots (upgrade prompt 9.3, TU1.08).

Reads <page>.png and <page>.json pairs written by UITests/TextBoxExportTests. For each text box the
background is the median colour of a 3 pt ring just outside the box, and the text colour is the box pixel
at the 98th percentile of luminance distance from that background. Text 24 pt tall or more is held to 3:1,
everything else to 4.5:1. A pixel probe is an estimate: anti-aliasing lowers the measured ratio, and a box
that covers an icon or a busy scene reads the scene.

Usage: python3 -I scripts/contrast_probe.py <dir> [--out report.md]
Needs Pillow. Exit status 1 when any box fails.
"""
import json, os, statistics, sys
from PIL import Image


def lum(c):
    def ch(v):
        v /= 255
        return v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4
    r, g, b = c[:3]
    return 0.2126 * ch(r) + 0.7152 * ch(g) + 0.0722 * ch(b)


def ratio(a, b):
    hi, lo = max(lum(a), lum(b)), min(lum(a), lum(b))
    return (hi + 0.05) / (lo + 0.05)


def probe(img, box, s):
    W, H = img.size
    x0, y0 = max(int(box["x"] * s), 0), max(int(box["y"] * s), 0)
    x1, y1 = min(int((box["x"] + box["w"]) * s), W), min(int((box["y"] + box["h"]) * s), H)
    if x1 - x0 < 2 or y1 - y0 < 2:
        return None
    px = img.load()
    pad = int(3 * s)
    ring = []
    for x in range(max(x0 - pad, 0), min(x1 + pad, W), 2):
        for y in (max(y0 - pad, 0), min(y1 + pad, H - 1)):
            ring.append(px[x, y])
    for y in range(max(y0 - pad, 0), min(y1 + pad, H), 2):
        for x in (max(x0 - pad, 0), min(x1 + pad, W - 1)):
            ring.append(px[x, y])
    bg = tuple(statistics.median(c[i] for c in ring) for i in range(3))
    bl = lum(bg)
    inner = sorted((px[x, y] for x in range(x0, x1) for y in range(y0, y1)), key=lambda c: abs(lum(c) - bl))
    # Not the single extreme pixel, so one stray pixel cannot pass a box.
    text = inner[max(int(len(inner) * 0.98) - 1, 0)]
    return ratio(text, bg)


def main():
    args = sys.argv[1:]
    if not args:
        print(__doc__)
        sys.exit(2)
    folder = args[0]
    out = args[args.index("--out") + 1] if "--out" in args else None
    lines = ["page | text | height pt | ratio | needs | result", "---|---|---|---|---|---"]
    failed = 0
    for name in sorted(f[:-5] for f in os.listdir(folder) if f.endswith(".json")):
        meta = json.load(open(os.path.join(folder, name + ".json")))
        img = Image.open(os.path.join(folder, name + ".png")).convert("RGB")
        s = meta.get("scale") or img.size[0] / 402
        for box in meta["boxes"]:
            if not box["label"].strip():
                continue
            r = probe(img, box, s)
            if r is None:
                continue
            need = 3.0 if box["h"] >= 24 else 4.5
            ok = r >= need
            failed += not ok
            label = box["label"].replace("|", "/").replace("\n", " ")[:40]
            lines.append(f"{name} | {label} | {box['h']:.0f} | {r:.2f} | {need} | {'pass' if ok else 'FAIL'}")
    lines.append(f"\n{failed} failing box(es)")
    text = "\n".join(lines)
    if out:
        open(out, "w").write(text + "\n")
    print(text)
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
