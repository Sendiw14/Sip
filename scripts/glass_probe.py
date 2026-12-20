#!/usr/bin/env python3
"""SP-U4: measure text contrast on tinted system glass over the scene.

Launches the Debug app's glass spike (`-SipSpike glass`) once per background, recipe and tint,
screenshots the simulator, and samples the glass pixels around each capsule's text (the
strips above and below the text and the round ends). Contrast is the WCAG ratio between the
text colour and the 5th-percentile-worst glass pixel; the result is the worst capsule.

Usage: python3 -I scripts/glass_probe.py <simulator udid> <out.md>
"""
import os, subprocess, sys, tempfile, time
from PIL import Image

root = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
udid, out_path = sys.argv[1], sys.argv[2]
backgrounds = {
    "day (S0202)": "S0202-today-58-percent-late-morning.png",
    "hot day (S0208)": "S0208-today-hot-day.png",
    "night (S0207)": "S0207-today-night.png",
    "reef day (S0501)": "S0501-reef-lagoon-level-4.png",
    "reef night (S0502)": "S0502-reef-night.png",
}
recipes = {"light": ([0.3, 0.5, 0.74, 0.9], (0x0B, 0x12, 0x20)), "dark": ([0.42, 0.6, 0.8], (255, 255, 255))}

def lum(rgb):
    def ch(c):
        c /= 255
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4
    r, g, b = rgb[:3]
    return 0.2126 * ch(r) + 0.7152 * ch(g) + 0.0722 * ch(b)

def ratio(a, b):
    la, lb = sorted([lum(a), lum(b)], reverse=True)
    return (la + 0.05) / (lb + 0.05)

def capsule_samples(img, cx, cy, s):
    """Glass pixels around the text of the capsule centred at (cx, cy) points."""
    pts = []
    for dx in range(-60, 61, 2):
        for dy in (-14, -13, 13, 14):
            pts.append((cx + dx, cy + dy))
    for dx in (88, 90, 92, -88, -90, -92):
        for dy in range(-6, 7, 2):
            pts.append((cx + dx, cy + dy))
    return [img.getpixel((int(x * s), int(y * s))) for x, y in pts]

rows = ["| Background | Recipe | Tint | Worst contrast | Median contrast | 4.5:1 |", "|---|---|---|---|---|---|"]
tmp = tempfile.mkdtemp()
for bg_name, file in backgrounds.items():
    bg = os.path.join(root, "design", "sip2", "screens", file)
    for recipe, (tints, text) in recipes.items():
        for tint in tints:
            subprocess.run(["xcrun", "simctl", "launch", "--terminate-running-process", udid, "com.example.sip",
                            "-SipSpike", "glass", "-SipSpikeBG", bg, "-SipSpikeRecipe", recipe, "-SipSpikeTint", str(tint)],
                           check=True, capture_output=True)
            shot = os.path.join(tmp, "shot.png")
            ref = Image.open(bg).convert("RGB")
            for attempt in range(6):
                time.sleep(4 if attempt == 0 else 2)
                subprocess.run(["xcrun", "simctl", "io", udid, "screenshot", shot], check=True, capture_output=True)
                img = Image.open(shot).convert("RGB")
                s = img.width / 402
                # The spike is up when a pixel away from the capsules matches the background render.
                probe = (2, 430)
                if sum(abs(a - b) for a, b in zip(img.getpixel((int(probe[0] * s), int(probe[1] * s))), ref.getpixel(probe))) < 30:
                    break
            else:
                sys.exit(f"spike did not appear for {bg_name} {recipe} {tint}")
            worst, medians = 99.0, []
            for row in range(9):
                for col in range(2):
                    values = sorted(ratio(text, p) for p in capsule_samples(img, 105 + col * 192, 60 + row * 90, s))
                    worst = min(worst, values[len(values) // 20])
                    medians.append(values[len(values) // 2])
            medians.sort()
            rows.append(f"| {bg_name} | glass.{recipe} | {tint} | {worst:.2f} | {medians[len(medians) // 2]:.2f} | {'pass' if worst >= 4.5 else 'fail'} |")
            print(rows[-1], flush=True)
            if recipe == "light" and tint == 0.74 or recipe == "dark" and tint == 0.42:
                img.save(os.path.join(os.path.dirname(out_path), f"glass-{recipe}-{file}"))

open(out_path, "w").write("# SP-U4 glass legibility\n\nText: 13 pt Semibold Rounded, ink on glass.light, white on glass.dark.\n"
                          "Worst = 5th percentile of glass pixels around the text, worst capsule of 18 placed over the render.\n\n"
                          + "\n".join(rows) + "\n")
