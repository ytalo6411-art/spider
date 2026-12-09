#!/usr/bin/env python3
"""Chroma-key, trim, and orient photoreal sprite parts for 2D Umbra."""
from __future__ import annotations

import json
import os
from PIL import Image, ImageFilter

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
RAW = os.path.join(ROOT, "assets/sprites")
OUT = os.path.join(ROOT, "assets/sprites")


def sample_key(im: Image.Image) -> tuple[int, int, int]:
    px = im.load()
    w, h = im.size
    samples = [
        px[2, 2], px[w - 3, 2], px[2, h - 3], px[w - 3, h - 3],
        px[w // 2, 2], px[2, h // 2],
    ]
    gs = [s for s in samples if len(s) >= 3 and s[1] > s[0] + 30 and s[1] > s[2] + 30]
    if not gs:
        return (0, 255, 0)
    r = sum(s[0] for s in gs) // len(gs)
    g = sum(s[1] for s in gs) // len(gs)
    b = sum(s[2] for s in gs) // len(gs)
    return (r, g, b)


def chroma(im: Image.Image) -> Image.Image:
    im = im.convert("RGBA")
    kr, kg, kb = sample_key(im)
    src = im.getdata()
    out = []
    for r, g, b, _a in src:
        dg = g - kr
        dr = r - kr
        db = b - kb
        # How much this pixel looks like the green screen.
        greenness = g - max(r, b)
        dist = abs(g - kg) + abs(r - kr) + abs(b - kb)
        if greenness > 38 and g > 90:
            t = min(1.0, (greenness - 18) / 70.0)
            alpha = int(255 * (1.0 - t))
            # despill
            g2 = min(g, max(r, b) + 6)
            out.append((r, g2, b, alpha))
        elif dist < 28 and g > 140:
            out.append((r, g, b, 0))
        else:
            # light despill on edges
            if greenness > 12:
                g2 = max(r, b)
                mix = min(1.0, greenness / 50.0)
                alpha = int(255 * (1.0 - mix * 0.35))
                out.append((r, g2, b, alpha))
            else:
                out.append((r, g, b, 255))
    im.putdata(out)
    return im


def trim(im: Image.Image, pad: int = 6) -> Image.Image:
    alpha = im.split()[-1]
    # slight max filter so hair tips stay
    bbox = alpha.point(lambda p: 255 if p > 12 else 0).getbbox()
    if not bbox:
        return im
    l, t, r, b = bbox
    l = max(0, l - pad)
    t = max(0, t - pad)
    r = min(im.width, r + pad)
    b = min(im.height, b + pad)
    return im.crop((l, t, r, b))


def crop_left_frac(im: Image.Image, frac: float) -> Image.Image:
    x = int(im.width * frac)
    return im.crop((x, 0, im.width, im.height))


def save(im: Image.Image, name: str) -> dict:
    path = os.path.join(OUT, name)
    im.save(path, "PNG", optimize=True)
    print(f"{name:22s} {im.size[0]:4d}x{im.size[1]:<4d}")
    return {"file": f"res://assets/sprites/{name}", "w": im.size[0], "h": im.size[1]}


def main() -> None:
    meta = {}
    jobs = [
        ("raw_ceph.png", "ceph.png", dict(rotate=-90)),
        ("raw_abdomen.png", "abdomen.png", dict(rotate=-90)),
        ("raw_coxa.png", "coxa.png", dict()),
        ("raw_femur.png", "femur.png", dict(crop_left=0.16)),
        ("raw_tibia.png", "tibia.png", dict(crop_left=0.10)),
        ("raw_tarsus.png", "tarsus.png", dict(crop_left=0.08)),
        ("raw_palp.png", "palp.png", dict()),
        ("raw_fly_fruit.png", "insect_vineta.png", dict()),
        ("raw_mosquito.png", "insect_nebula.png", dict()),
        ("raw_housefly.png", "insect_cinder.png", dict()),
    ]
    for src, dst, opt in jobs:
        p = os.path.join(RAW, src)
        if not os.path.exists(p):
            print("missing", src)
            continue
        im = chroma(Image.open(p))
        im = trim(im, pad=8)
        if opt.get("crop_left"):
            im = crop_left_frac(im, opt["crop_left"])
            im = trim(im, pad=4)
        if opt.get("rotate"):
            im = im.rotate(opt["rotate"], expand=True, resample=Image.Resampling.BICUBIC)
            im = trim(im, pad=4)
        meta[dst] = save(im, dst)

    # moth / firefly stand-ins from existing photos until dedicated shots exist
    cinder = Image.open(os.path.join(OUT, "insect_cinder.png")).convert("RGBA")
    moth = Image.new("RGBA", cinder.size)
    px = []
    for r, g, b, a in cinder.getdata():
        px.append((min(255, int(r * 1.15)), min(255, int(g * 0.95)), int(b * 0.75), a))
    moth.putdata(px)
    moth = moth.resize((int(cinder.width * 1.35), int(cinder.height * 1.2)), Image.Resampling.LANCZOS)
    meta["insect_dustwing.png"] = save(moth, "insect_dustwing.png")

    vineta = Image.open(os.path.join(OUT, "insect_vineta.png")).convert("RGBA")
    lamp = Image.new("RGBA", vineta.size)
    px = []
    for r, g, b, a in vineta.getdata():
        px.append((int(r * 0.45), min(255, int(g * 1.1) + 40), int(b * 0.4), a))
    lamp.putdata(px)
    meta["insect_lampyr.png"] = save(lamp, "insect_lampyr.png")

    # contact shadow
    sw, sh = 256, 140
    shad = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
    sp = shad.load()
    cx, cy = sw / 2, sh / 2
    for y in range(sh):
        for x in range(sw):
            u = (x - cx) / (sw * 0.42)
            v = (y - cy) / (sh * 0.38)
            d = u * u + v * v
            a = int(max(0.0, 110 * (1.0 - d)) if d < 1 else 0)
            sp[x, y] = (0, 0, 0, a)
    shad = shad.filter(ImageFilter.GaussianBlur(6))
    meta["shadow.png"] = save(shad, "shadow.png")

    with open(os.path.join(OUT, "atlas.json"), "w") as f:
        json.dump(meta, f, indent=2)
    print("done")


if __name__ == "__main__":
    main()
