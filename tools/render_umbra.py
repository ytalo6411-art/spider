#!/usr/bin/env python3
"""Render Umbra 2D rig poses for visual QA (same numbers as anatomy.json)."""
from __future__ import annotations

import json
import math
import os
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
SPR = os.path.join(ROOT, "assets/sprites")
ANAT = os.path.join(ROOT, "assets/spider/anatomy.json")
OUT = os.path.join(ROOT, "preview/qa")


def load_rgba(name: str) -> Image.Image:
    return Image.open(os.path.join(SPR, name)).convert("RGBA")


def wrap_pi(a: float) -> float:
    while a > math.pi:
        a -= math.tau
    while a < -math.pi:
        a += math.tau
    return a


def ik2(origin, target, l1, l2, body):
    dx = target[0] - origin[0]
    dy = target[1] - origin[1]
    d = math.hypot(dx, dy)
    if d < 0.001:
        dx, dy, d = 1.0, 0.0, 1.0
    min_d = abs(l1 - l2) + 1.5
    max_d = l1 + l2 - 1.2
    if d > max_d:
        dx *= max_d / d
        dy *= max_d / d
        d = max_d
    elif d < min_d:
        dx *= min_d / d
        dy *= min_d / d
        d = min_d
    foot_ang = math.atan2(dy, dx)
    cos_a = max(-1.0, min(1.0, (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)))
    off = math.acos(cos_a)
    def knee(sign):
        a = foot_ang + sign * off
        return (origin[0] + math.cos(a) * l1, origin[1] + math.sin(a) * l1)
    ka, kb = knee(-1), knee(1)
    da = math.hypot(ka[0] - body[0], ka[1] - body[1])
    db = math.hypot(kb[0] - body[0], kb[1] - body[1])
    knee_p = kb if db > da else ka
    foot = (origin[0] + dx, origin[1] + dy)
    return origin, knee_p, foot


def clamp_hip(origin, knee, l1, heading, side, hip_min, hip_max):
    rel = wrap_pi(math.atan2(knee[1] - origin[1], knee[0] - origin[0]) - heading)
    if side < 0:
        rel = max(-hip_max, min(-hip_min, rel))
    else:
        rel = max(hip_min, min(hip_max, rel))
    return (origin[0] + math.cos(heading + rel) * l1, origin[1] + math.sin(heading + rel) * l1)


def keep_outside(p, body, radius):
    dx, dy = p[0] - body[0], p[1] - body[1]
    d = math.hypot(dx, dy)
    if d >= radius:
        return p
    if d < 0.01:
        return (body[0] + radius, body[1])
    return (body[0] + dx / d * radius, body[1] + dy / d * radius)


def world_attach(body, heading, attach):
    c, s = math.cos(heading), math.sin(heading)
    return (
        body[0] + attach[0] * c - attach[1] * s,
        body[1] + attach[0] * s + attach[1] * c,
    )


def home(body, heading, leg, reach, radius):
    a = heading + leg["yaw"]
    o = world_attach(body, heading, leg["attach"])
    return keep_outside((o[0] + math.cos(a) * reach, o[1] + math.sin(a) * reach), body, radius)


def blit_bone(dst, src, ax, ay, bx, by, flip):
    length = math.hypot(bx - ax, by - ay)
    if length < 0.5:
        return
    sc = length / src.width
    nw = max(1, int(round(src.width * sc)))
    nh = max(1, int(round(src.height * sc)))
    spr = src.resize((nw, nh), Image.Resampling.LANCZOS)
    if flip:
        spr = spr.transpose(Image.Transpose.FLIP_TOP_BOTTOM)
    ang = math.atan2(by - ay, bx - ax)
    deg = -math.degrees(ang)
    theta = math.radians(deg)
    cx, cy = 0.0, nh / 2.0
    corners = [(0, 0), (nw, 0), (nw, nh), (0, nh)]
    c, s = math.cos(theta), math.sin(theta)

    def rot(px, py):
        dx, dy = px - cx, py - cy
        return dx * c - dy * s, dx * s + dy * c

    rs = [rot(px, py) for px, py in corners]
    minx = min(x for x, _y in rs)
    miny = min(y for _x, y in rs)
    rot_img = spr.rotate(deg, expand=True, resample=Image.Resampling.BICUBIC)
    px_out = -minx
    py_out = -miny
    paste_x = int(round(ax - px_out))
    paste_y = int(round(ay - py_out))
    layer = Image.new("RGBA", dst.size, (0, 0, 0, 0))
    layer.paste(rot_img, (paste_x, paste_y), rot_img)
    dst.alpha_composite(layer)


def blit_pivot(dst, src, x, y, rot, scale, pu, pv):
    nw = max(1, int(round(src.width * scale)))
    nh = max(1, int(round(src.height * scale)))
    spr = src.resize((nw, nh), Image.Resampling.LANCZOS)
    deg = -math.degrees(rot)
    theta = math.radians(deg)
    cx, cy = pu * nw, pv * nh
    corners = [(0, 0), (nw, 0), (nw, nh), (0, nh)]
    c, s = math.cos(theta), math.sin(theta)

    def r(px, py):
        dx, dy = px - cx, py - cy
        return dx * c - dy * s, dx * s + dy * c

    rs = [r(px, py) for px, py in corners]
    minx = min(a for a, _b in rs)
    miny = min(b for _a, b in rs)
    rot_img = spr.rotate(deg, expand=True, resample=Image.Resampling.BICUBIC)
    layer = Image.new("RGBA", dst.size, (0, 0, 0, 0))
    layer.paste(rot_img, (int(round(x + minx)), int(round(y + miny))), rot_img)
    # pivot relative (0,0) maps to rot_img (-minx, -miny)
    layer = Image.new("RGBA", dst.size, (0, 0, 0, 0))
    layer.paste(rot_img, (int(round(x - (-minx))), int(round(y - (-miny)))), rot_img)
    dst.alpha_composite(layer)


def solve_leg(body, heading, leg, foot, anat):
    origin = world_attach(body, heading, leg["attach"])
    l1 = anat["femur"]
    l2 = anat["tibia"] + anat["tarsus"]
    _o, knee, _f = ik2(origin, foot, l1, l2, body)
    knee = clamp_hip(origin, knee, l1, heading, leg["side"], anat["hip_min"], anat["hip_max"])
    lx, ly = foot[0] - knee[0], foot[1] - knee[1]
    ll = math.hypot(lx, ly) or 1.0
    cl = min(ll, l2)
    tip = (knee[0] + lx / ll * cl, knee[1] + ly / ll * cl)
    return origin, knee, tip


def render_pose(name, heading, feet_fn, dangling=False):
    anat = json.load(open(ANAT))
    body_img = load_rgba("body.png")
    upper = load_rgba("leg_upper.png")
    mid = load_rgba("leg_mid.png")
    tip = load_rgba("leg_tip.png")
    W, H = 420, 320
    canvas = Image.new("RGBA", (W, H), (36, 72, 40, 255))
    body = (W / 2, H / 2 + 8)
    reach = (anat["femur"] + anat["tibia"] + anat["tarsus"]) * anat["reach_mul"]
    tibia = anat["tibia"]
    chains = []
    for i, leg in enumerate(anat["legs"]):
        if dangling:
            o = world_attach(body, heading, leg["attach"])
            sway = math.sin(leg["yaw"] * 3) * 10
            foot = (o[0] + math.cos(heading + leg["yaw"]) * 16 + sway, o[1] + 36)
        else:
            foot = feet_fn(i, leg, body, heading, reach, anat)
        o, knee, ft = solve_leg(body, heading, leg, foot, anat)
        chains.append((leg, o, knee, ft))

    # legs first
    for leg, o, knee, ft in chains:
        dx, dy = ft[0] - knee[0], ft[1] - knee[1]
        ll = math.hypot(dx, dy) or 1
        midp = (knee[0] + dx / ll * tibia, knee[1] + dy / ll * tibia)
        flip = leg["side"] < 0
        blit_bone(canvas, upper, o[0], o[1], knee[0], knee[1], flip)
        blit_bone(canvas, mid, knee[0], knee[1], midp[0], midp[1], flip)
        blit_bone(canvas, tip, midp[0], midp[1], ft[0], ft[1], flip)

    sc = anat["body_display_width"] / body_img.width
    blit_pivot(canvas, body_img, body[0], body[1], heading, sc, anat["body"]["pivot_u"], anat["body"]["pivot_v"])

    draw = ImageDraw.Draw(canvas)
    draw.text((12, 10), name, fill=(232, 220, 200, 255))
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".png")
    canvas.save(path)
    print("wrote", path)
    return path


def main():
    anat = json.load(open(ANAT))
    reach = (anat["femur"] + anat["tibia"] + anat["tarsus"]) * anat["reach_mul"]

    def homes(i, leg, body, heading, reach, anat):
        return home(body, heading, leg, reach, anat["body_radius"])

    def walk(phase_a_lift=True, lift=6.0):
        def fn(i, leg, body, heading, reach, anat):
            h = home(body, heading, leg, reach, anat["body_radius"])
            group_a = leg["group"] == "A"
            if group_a == phase_a_lift:
                o = world_attach(body, heading, leg["attach"])
                ix, iy = o[0] - h[0], o[1] - h[1]
                il = math.hypot(ix, iy) or 1
                return (h[0] + ix / il * lift, h[1] + iy / il * lift)
            return h
        return fn

    def turning(old_h, new_h):
        def fn(i, leg, body, heading, reach, anat):
            # some feet still at old heading
            if i % 2 == 0:
                return home(body, old_h, leg, reach, anat["body_radius"])
            return home(body, new_h, leg, reach, anat["body_radius"])
        return fn

    render_pose("01_idle", -math.pi / 2, homes)
    render_pose("02_walk_left", math.pi, walk(True, 5.5))
    render_pose("03_walk_right", 0.0, walk(True, 5.5))
    render_pose("04_turn", math.pi / 4, turning(0.0, math.pi / 4))
    render_pose("05_run", -math.pi / 2, walk(False, 7.0))
    render_pose("06_pounce", -math.pi / 2, walk(True, 3.0))
    render_pose("07_drag", -math.pi / 2, homes, dangling=True)
    render_pose("08_climb", -math.pi / 2, walk(True, 4.0))

    # contact sheet
    files = sorted(f for f in os.listdir(OUT) if f.endswith(".png") and f[0].isdigit())
    imgs = [Image.open(os.path.join(OUT, f)).convert("RGBA") for f in files]
    cols, rows = 4, 2
    w, h = imgs[0].size
    sheet = Image.new("RGBA", (cols * w, rows * h), (20, 40, 22, 255))
    for i, im in enumerate(imgs[:8]):
        sheet.paste(im, ((i % cols) * w, (i // cols) * h))
    sheet_path = os.path.join(OUT, "sheet.png")
    sheet.save(sheet_path)
    print("sheet", sheet_path)


if __name__ == "__main__":
    main()
