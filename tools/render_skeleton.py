#!/usr/bin/env python3
"""IK skeleton only — verifies hips, sides, no stretch, no cross."""
from __future__ import annotations
import json, math, os
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
ANAT = json.load(open(os.path.join(ROOT, "assets/spider/anatomy.json")))
OUT = os.path.join(ROOT, "preview/qa")


def wrap_pi(a):
    while a > math.pi: a -= math.tau
    while a < -math.pi: a += math.tau
    return a

def ik2(origin, target, l1, l2, body):
    dx, dy = target[0]-origin[0], target[1]-origin[1]
    d = math.hypot(dx, dy) or 1
    min_d, max_d = abs(l1-l2)+1.5, l1+l2-1.2
    if d > max_d: dx *= max_d/d; dy *= max_d/d; d = max_d
    elif d < min_d: dx *= min_d/d; dy *= min_d/d; d = min_d
    foot_ang = math.atan2(dy, dx)
    cos_a = max(-1, min(1, (l1*l1 + d*d - l2*l2)/(2*l1*d)))
    off = math.acos(cos_a)
    def knee(sign):
        a = foot_ang + sign*off
        return (origin[0]+math.cos(a)*l1, origin[1]+math.sin(a)*l1)
    ka, kb = knee(-1), knee(1)
    da = math.hypot(ka[0]-body[0], ka[1]-body[1])
    db = math.hypot(kb[0]-body[0], kb[1]-body[1])
    return origin, (kb if db>da else ka), (origin[0]+dx, origin[1]+dy)

def clamp_hip(origin, knee, l1, heading, side, hip_min, hip_max):
    rel = wrap_pi(math.atan2(knee[1]-origin[1], knee[0]-origin[0]) - heading)
    if side < 0: rel = max(-hip_max, min(-hip_min, rel))
    else: rel = max(hip_min, min(hip_max, rel))
    return (origin[0]+math.cos(heading+rel)*l1, origin[1]+math.sin(heading+rel)*l1)

def keep_outside(p, body, radius):
    dx, dy = p[0]-body[0], p[1]-body[1]
    d = math.hypot(dx, dy)
    if d >= radius: return p
    if d < 0.01: return (body[0]+radius, body[1])
    return (body[0]+dx/d*radius, body[1]+dy/d*radius)

def attach(body, heading, a):
    c, s = math.cos(heading), math.sin(heading)
    return (body[0]+a[0]*c - a[1]*s, body[1]+a[0]*s + a[1]*c)

def home(body, heading, leg, reach):
    o = attach(body, heading, leg["attach"])
    ang = heading + leg["yaw"]
    return keep_outside((o[0]+math.cos(ang)*reach, o[1]+math.sin(ang)*reach), body, ANAT["body_radius"])

def draw_pose(name, heading, foot_fn):
    W,H = 360, 280
    im = Image.new("RGBA", (W,H), (30, 58, 34, 255))
    d = ImageDraw.Draw(im)
    body = (W/2, H/2)
    reach = (ANAT["femur"]+ANAT["tibia"]+ANAT["tarsus"])*ANAT["reach_mul"]
    l1, l2 = ANAT["femur"], ANAT["tibia"]+ANAT["tarsus"]
    # body oval in local (forward X, right Y) rotated
    pts = []
    for t in range(24):
        a = t/24*math.tau
        lx, ly = math.cos(a)*28, math.sin(a)*18
        c, s = math.cos(heading), math.sin(heading)
        pts.append((body[0]+lx*c-ly*s, body[1]+lx*s+ly*c))
    d.polygon(pts, outline=(220,180,120), width=2)
    # eyes
    c, s = math.cos(heading), math.sin(heading)
    ex, ey = body[0]+22*c, body[1]+22*s
    d.ellipse((ex-4,ey-4,ex+4,ey+4), fill=(40,30,20))
    issues = []
    for i, leg in enumerate(ANAT["legs"]):
        o = attach(body, heading, leg["attach"])
        foot = foot_fn(i, leg, body, heading, reach)
        _o, knee, _f = ik2(o, foot, l1, l2, body)
        knee = clamp_hip(o, knee, l1, heading, leg["side"], ANAT["hip_min"], ANAT["hip_max"])
        lx, ly = foot[0]-knee[0], foot[1]-knee[1]
        ll = math.hypot(lx, ly) or 1
        cl = min(ll, l2)
        tip = (knee[0]+lx/ll*cl, knee[1]+ly/ll*cl)
        femur_len = math.hypot(knee[0]-o[0], knee[1]-o[1])
        tibia_len = math.hypot(tip[0]-knee[0], tip[1]-knee[1])
        if abs(femur_len - l1) > 0.6: issues.append(f"{leg['name']} femur stretch {femur_len:.1f}")
        if tibia_len > l2 + 0.6: issues.append(f"{leg['name']} tibia stretch {tibia_len:.1f}")
        # side check: femur should stay on its side
        rel = wrap_pi(math.atan2(knee[1]-o[1], knee[0]-o[0]) - heading)
        if leg["side"] < 0 and rel > 0: issues.append(f"{leg['name']} crossed to +")
        if leg["side"] > 0 and rel < 0: issues.append(f"{leg['name']} crossed to -")
        col = (90, 170, 255) if leg["group"]=="A" else (255, 170, 80)
        d.line([o, knee], fill=col, width=3)
        d.line([knee, tip], fill=col, width=2)
        d.ellipse((o[0]-2.5,o[1]-2.5,o[0]+2.5,o[1]+2.5), fill=(20,12,8))
        d.ellipse((knee[0]-2,knee[1]-2,knee[0]+2,knee[1]+2), fill=col)
        d.ellipse((tip[0]-1.5,tip[1]-1.5,tip[0]+1.5,tip[1]+1.5), fill=(240,230,210))
    d.text((10,8), name, fill=(240,230,210))
    if issues:
        d.text((10,H-18), "; ".join(issues)[:60], fill=(255,80,80))
        print(name, "ISSUES", issues)
    else:
        print(name, "ok")
    os.makedirs(OUT, exist_ok=True)
    im.save(os.path.join(OUT, f"sk_{name}.png"))
    return issues

def main():
    reach = (ANAT["femur"]+ANAT["tibia"]+ANAT["tarsus"])*ANAT["reach_mul"]
    def homes(i, leg, body, heading, reach):
        return home(body, heading, leg, reach)
    def lifted(phase_a=True, lift=6):
        def fn(i, leg, body, heading, reach):
            h = home(body, heading, leg, reach)
            if (leg["group"]=="A") == phase_a:
                o = attach(body, heading, leg["attach"])
                ix, iy = o[0]-h[0], o[1]-h[1]
                il = math.hypot(ix,iy) or 1
                return (h[0]+ix/il*lift, h[1]+iy/il*lift)
            return h
        return fn
    all_i = []
    all_i += draw_pose("idle", -math.pi/2, homes)
    all_i += draw_pose("walk_left", math.pi, lifted(True))
    all_i += draw_pose("walk_right", 0.0, lifted(True))
    all_i += draw_pose("turn", math.pi/4, homes)
    all_i += draw_pose("run", -math.pi/2, lifted(False, 7))
    print("total issues", len(all_i))

if __name__ == "__main__":
    main()
