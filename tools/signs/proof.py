#!/usr/bin/env python3
"""Holds Godot's shaping (build/proof_godot.bin) against Chrome's (build/proof_chrome.bin), word by word.
A dot counts as different only if the other picture has nothing within one dot of it."""
import json, os
from PIL import Image, ImageChops, ImageFilter, ImageDraw
B = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "build"); W, H = 640, 120
L = json.load(open(B + "/proof_words.json")); a = open(B + "/proof_godot.bin", "rb").read(); b = open(B + "/proof_chrome.bin", "rb").read(); wd = json.load(open(B + "/proof_widths.json"))
cnt = lambda im: sum(im.point(lambda v: 255 if v > 150 else 0).histogram()[255:]); worst = []; rows = []
for i, o in enumerate(L):
    g, c = [Image.frombytes("L", (W, H), x[i * W * H:(i + 1) * W * H]) for x in (a, b)]
    dark = cnt(g); lost = cnt(ImageChops.subtract(g, c.filter(ImageFilter.MaxFilter(3)))) + cnt(ImageChops.subtract(c, g.filter(ImageFilter.MaxFilter(3))))
    worst.append((lost / max(1, dark), abs(wd[i] - o["wide"]), o["ta"], o["font"])); rows.append((g, c))
worst_s = sorted(worst, reverse=True); print(len(L), "words. Largest share of dots that differ:", [(round(100 * w[0], 2), round(w[1], 1), w[2], w[3]) for w in worst_s[:6]])
print("words over 1 %:", sum(w[0] > .01 for w in worst), " widest width gap, dots:", round(max(w[1] for w in worst), 2))
n = len(L) // 2; col = 3; R = (n + col - 1) // col; out = Image.new("RGB", (col * 640, R * 62), "white")
for i in range(n):
    g, c = rows[i]; x = Image.merge("RGB", (ImageChops.invert(g), ImageChops.invert(ImageChops.lighter(g, c)), ImageChops.invert(c))); out.paste(x.crop((0, 28, 640, 100)).resize((551, 62)), (i % col * 640, i // col * 62))
out.save(B + "/../previews/proof_overlay.png")
