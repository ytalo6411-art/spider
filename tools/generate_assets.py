#!/usr/bin/env python3
"""Generate original PNG textures and WAV sounds for Umbra (no third-party deps)."""
from __future__ import annotations

import math
import os
import struct
import wave
import zlib

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))


def chunk(tag: bytes, data: bytes) -> bytes:
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)


def write_png(path: str, width: int, height: int, rgba: bytearray) -> None:
    raw = bytearray()
    row = width * 4
    for y in range(height):
        raw.append(0)
        raw.extend(rgba[y * row : (y + 1) * row])
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n")
        f.write(chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)))
        f.write(chunk(b"IDAT", zlib.compress(bytes(raw), 9)))
        f.write(chunk(b"IEND", b""))


def clamp(x: float, a: float = 0.0, b: float = 1.0) -> float:
    return a if x < a else b if x > b else x


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def hash2(ix: int, iy: int, seed: int) -> float:
    n = (ix * 374761393 + iy * 668265263 + seed * 1442695041) & 0x7FFFFFFF
    n = (n ^ (n >> 13)) * 1274126177
    return ((n ^ (n >> 16)) & 0x7FFFFFFF) / 2147483647.0


def value_noise(x: float, y: float, seed: int) -> float:
    x0 = math.floor(x)
    y0 = math.floor(y)
    fx = x - x0
    fy = y - y0
    fx = fx * fx * (3 - 2 * fx)
    fy = fy * fy * (3 - 2 * fy)
    v00 = hash2(int(x0), int(y0), seed)
    v10 = hash2(int(x0) + 1, int(y0), seed)
    v01 = hash2(int(x0), int(y0) + 1, seed)
    v11 = hash2(int(x0) + 1, int(y0) + 1, seed)
    return lerp(lerp(v00, v10, fx), lerp(v01, v11, fx), fy)


def fbm(x: float, y: float, seed: int, octaves: int = 5) -> float:
    a = 0.0
    w = 0.5
    s = 0.0
    for i in range(octaves):
        a += w * value_noise(x, y, seed + i * 17)
        s += w
        x *= 2.03
        y *= 2.03
        w *= 0.5
    return a / s


def mix_rgb(a, b, t):
    t = clamp(t)
    return (lerp(a[0], b[0], t), lerp(a[1], b[1], t), lerp(a[2], b[2], t))


def to_u8(c: float) -> int:
    return int(clamp(c) * 255.0 + 0.5)


def put(rgba: bytearray, w: int, x: int, y: int, r: float, g: float, b: float, a: float = 1.0) -> None:
    i = (y * w + x) * 4
    rgba[i] = to_u8(r)
    rgba[i + 1] = to_u8(g)
    rgba[i + 2] = to_u8(b)
    rgba[i + 3] = to_u8(a)


def height_to_normal(hmap, w, h, scale=8.0):
    out = bytearray(w * h * 4)
    for y in range(h):
        for x in range(w):
            hl = hmap[y * w + (x - 1) % w]
            hr = hmap[y * w + (x + 1) % w]
            hu = hmap[((y - 1) % h) * w + x]
            hd = hmap[((y + 1) % h) * w + x]
            dx = (hl - hr) * scale
            dy = (hu - hd) * scale
            nlen = math.sqrt(dx * dx + dy * dy + 1.0)
            nr = dx / nlen * 0.5 + 0.5
            ng = dy / nlen * 0.5 + 0.5
            nb = 1.0 / nlen * 0.5 + 0.5
            put(out, w, x, y, nr, ng, nb, 1.0)
    return out


def gen_cephalothorax(size: int = 512):
    albedo = bytearray(size * size * 4)
    rough = bytearray(size * size * 4)
    height = [0.0] * (size * size)
    bronze = (0.42, 0.26, 0.12)
    ink = (0.07, 0.05, 0.04)
    chitin = (0.16, 0.10, 0.07)
    cream = (0.55, 0.42, 0.28)
    for y in range(size):
        for x in range(size):
            u = x / (size - 1)
            v = y / (size - 1)
            n = fbm(u * 10.0, v * 12.0, 11)
            n2 = fbm(u * 28.0, v * 28.0, 29)
            # dorsal (v small) darker, ventral paler
            col = mix_rgb(chitin, cream, 0.12 + 0.35 * v)
            # median bronze stripe
            stripe = math.exp(-((u - 0.5) * 9.0) ** 2) * (1.0 - v * 0.4)
            col = mix_rgb(col, bronze, 0.55 * stripe)
            # cephalic groove
            groove = math.exp(-((u - 0.5) * 22.0) ** 2) * math.exp(-((v - 0.42) * 10.0) ** 2)
            col = mix_rgb(col, ink, 0.45 * groove)
            # eye band (front ~ u=0.25 and 0.75 wrap, v~0.38)
            for eu, ev, rad, dark in (
                (0.50, 0.22, 0.07, 0.85),  # AME pair region
                (0.38, 0.28, 0.045, 0.7),
                (0.62, 0.28, 0.045, 0.7),
                (0.32, 0.40, 0.03, 0.55),
                (0.68, 0.40, 0.03, 0.55),
            ):
                d = math.hypot((u - eu) * 1.1, (v - ev) * 1.3)
                if d < rad:
                    col = mix_rgb(col, ink, dark * (1.0 - d / rad))
            # setae noise
            col = mix_rgb(col, bronze, 0.12 * n)
            col = (
                clamp(col[0] * (0.88 + 0.22 * n2)),
                clamp(col[1] * (0.88 + 0.22 * n2)),
                clamp(col[2] * (0.86 + 0.2 * n2)),
            )
            # micro speckles
            if n2 > 0.78:
                col = mix_rgb(col, cream, 0.25)
            h = 0.45 + 0.35 * n + 0.15 * stripe - 0.3 * groove
            height[y * size + x] = h
            put(albedo, size, x, y, col[0], col[1], col[2], 1.0)
            r = clamp(0.38 + 0.28 * n2 - 0.12 * stripe)
            put(rough, size, x, y, r, r, r, 1.0)
    return albedo, rough, height_to_normal(height, size, size, 10.0)


def gen_abdomen(size: int = 512):
    albedo = bytearray(size * size * 4)
    rough = bytearray(size * size * 4)
    height = [0.0] * (size * size)
    base = (0.20, 0.13, 0.08)
    pale = (0.62, 0.50, 0.34)
    mark = (0.10, 0.07, 0.05)
    bronze = (0.38, 0.22, 0.10)
    for y in range(size):
        for x in range(size):
            u = x / (size - 1)
            v = y / (size - 1)
            n = fbm(u * 9.0, v * 11.0, 41)
            n2 = fbm(u * 31.0, v * 31.0, 7)
            col = mix_rgb(base, pale, 0.15 + 0.5 * v * v)
            # cardiac mark
            cx = (u - 0.5) * 6.0
            cy = (v - 0.28) * 4.0
            cardiac = math.exp(-(cx * cx + cy * cy * 1.8))
            col = mix_rgb(col, bronze, 0.55 * cardiac)
            # chevrons
            chev = 0.0
            for k in range(5):
                yy = 0.38 + k * 0.10
                w = 0.18 + k * 0.03
                chev += math.exp(-((v - yy) * 28.0) ** 2) * math.exp(-((abs(u - 0.5) - w * (1.0 - v)) * 18.0) ** 2)
            col = mix_rgb(col, mark, clamp(chev * 0.85))
            # sides paler
            side = abs(u - 0.5) * 2.0
            col = mix_rgb(col, pale, 0.22 * side * v)
            col = (
                clamp(col[0] * (0.9 + 0.18 * n)),
                clamp(col[1] * (0.9 + 0.16 * n)),
                clamp(col[2] * (0.88 + 0.14 * n)),
            )
            if n2 > 0.82:
                col = mix_rgb(col, pale, 0.2)
            h = 0.5 + 0.3 * n - 0.2 * chev + 0.15 * cardiac
            height[y * size + x] = h
            put(albedo, size, x, y, col[0], col[1], col[2], 1.0)
            r = clamp(0.42 + 0.3 * n2)
            put(rough, size, x, y, r, r, r, 1.0)
    return albedo, rough, height_to_normal(height, size, size, 8.0)


def gen_leg(size: int = 256):
    albedo = bytearray(size * size * 4)
    rough = bytearray(size * size * 4)
    height = [0.0] * (size * size)
    dark = (0.12, 0.08, 0.06)
    mid = (0.22, 0.14, 0.09)
    band = (0.58, 0.46, 0.30)
    for y in range(size):
        for x in range(size):
            u = x / (size - 1)
            v = y / (size - 1)
            n = fbm(u * 6.0, v * 18.0, 90)
            n2 = fbm(u * 40.0, v * 40.0, 3)
            col = mix_rgb(dark, mid, 0.4 + 0.3 * n)
            # longitudinal setae streaks
            streak = abs(math.sin(u * math.pi * 8.0 + n * 2.0))
            col = mix_rgb(col, mid, 0.15 * streak)
            # two pale annuli
            for center, width in ((0.28, 0.05), (0.68, 0.045), (0.9, 0.03)):
                d = abs(v - center)
                if d < width:
                    col = mix_rgb(col, band, 1.0 - d / width)
            # distal slightly paler
            col = mix_rgb(col, band, 0.08 * v)
            col = (
                clamp(col[0] * (0.9 + 0.2 * n2)),
                clamp(col[1] * (0.9 + 0.18 * n2)),
                clamp(col[2] * (0.88 + 0.16 * n2)),
            )
            h = 0.4 + 0.25 * n + 0.2 * streak
            height[y * size + x] = h
            put(albedo, size, x, y, col[0], col[1], col[2], 1.0)
            r = clamp(0.4 + 0.25 * n2)
            put(rough, size, x, y, r, r, r, 1.0)
    return albedo, rough, height_to_normal(height, size, size, 6.0)


def gen_silk(size: int = 128):
    albedo = bytearray(size * size * 4)
    for y in range(size):
        for x in range(size):
            u = x / (size - 1)
            n = fbm(u * 20.0, y / size * 4.0, 5)
            a = 0.35 + 0.45 * n
            c = 0.86 + 0.1 * n
            put(albedo, size, x, y, c, c * 0.98, c * 0.92, a)
    return albedo


def gen_ui_noise(size: int = 256):
    albedo = bytearray(size * size * 4)
    for y in range(size):
        for x in range(size):
            n = fbm(x / 40.0, y / 40.0, 2)
            c = 0.04 + 0.05 * n
            put(albedo, size, x, y, c, c * 0.95, c * 0.9, 1.0)
    return albedo


def write_wav(path: str, samples, sr: int = 22050) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path, "w") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        frames = b"".join(struct.pack("<h", max(-32767, min(32767, int(s * 32767)))) for s in samples)
        w.writeframes(frames)


def env_sine(t, freq, amp, decay):
    return amp * math.sin(2 * math.pi * freq * t) * math.exp(-t * decay)


def noise_at(i, seed):
    return hash2(i, seed, 99) * 2.0 - 1.0


def gen_sounds(sr: int = 22050):
    out = os.path.join(ROOT, "assets/sounds")

    def render(seconds, fn):
        n = int(sr * seconds)
        return [clamp(fn(i / sr, i), -1, 1) for i in range(n)]

    write_wav(
        os.path.join(out, "foot_tick.wav"),
        render(0.07, lambda t, i: env_sine(t, 1800 + 400 * noise_at(i, 1), 0.18, 70) + 0.04 * noise_at(i, 2) * math.exp(-t * 80)),
    )
    write_wav(
        os.path.join(out, "silk_rub.wav"),
        render(0.35, lambda t, i: 0.08 * noise_at(i, 3) * math.exp(-t * 6) + env_sine(t, 2400, 0.03, 12)),
    )
    write_wav(
        os.path.join(out, "web_twang.wav"),
        render(0.55, lambda t, i: env_sine(t, 420, 0.12, 7) + env_sine(t, 840, 0.05, 10) + env_sine(t, 210, 0.04, 6)),
    )
    write_wav(
        os.path.join(out, "web_break.wav"),
        render(0.25, lambda t, i: env_sine(t, 190, 0.16, 14) + 0.1 * noise_at(i, 4) * math.exp(-t * 18)),
    )
    write_wav(
        os.path.join(out, "wing_buzz.wav"),
        render(0.4, lambda t, i: 0.09 * math.sin(2 * math.pi * (220 + 30 * math.sin(2 * math.pi * 8 * t)) * t) * (0.6 + 0.4 * noise_at(i, 5))),
    )
    write_wav(
        os.path.join(out, "wing_light.wav"),
        render(0.3, lambda t, i: 0.06 * math.sin(2 * math.pi * (160 + 40 * math.sin(2 * math.pi * 6 * t)) * t)),
    )
    write_wav(
        os.path.join(out, "eat_soft.wav"),
        render(0.4, lambda t, i: env_sine(t, 90, 0.1, 8) + 0.04 * noise_at(i, 6) * math.exp(-t * 7)),
    )
    write_wav(
        os.path.join(out, "molt_crack.wav"),
        render(0.7, lambda t, i: env_sine(t, 110, 0.08, 4) + env_sine(t, 340, 0.05, 6) + 0.05 * noise_at(i, 7) * math.exp(-t * 5)),
    )
    write_wav(
        os.path.join(out, "startle.wav"),
        render(0.18, lambda t, i: env_sine(t, 880, 0.07, 20) + env_sine(t, 220, 0.05, 16)),
    )
    write_wav(
        os.path.join(out, "groom.wav"),
        render(0.2, lambda t, i: 0.05 * noise_at(i, 8) * math.exp(-t * 10) + env_sine(t, 1600, 0.03, 22)),
    )


def main():
    tex = os.path.join(ROOT, "assets/textures")
    a, r, n = gen_cephalothorax(512)
    write_png(os.path.join(tex, "ceph_albedo.png"), 512, 512, a)
    write_png(os.path.join(tex, "ceph_rough.png"), 512, 512, r)
    write_png(os.path.join(tex, "ceph_normal.png"), 512, 512, n)
    a, r, n = gen_abdomen(512)
    write_png(os.path.join(tex, "abdomen_albedo.png"), 512, 512, a)
    write_png(os.path.join(tex, "abdomen_rough.png"), 512, 512, r)
    write_png(os.path.join(tex, "abdomen_normal.png"), 512, 512, n)
    a, r, n = gen_leg(256)
    write_png(os.path.join(tex, "leg_albedo.png"), 256, 256, a)
    write_png(os.path.join(tex, "leg_rough.png"), 256, 256, r)
    write_png(os.path.join(tex, "leg_normal.png"), 256, 256, n)
    write_png(os.path.join(tex, "silk.png"), 128, 128, gen_silk(128))
    write_png(os.path.join(tex, "ui_grain.png"), 256, 256, gen_ui_noise(256))
    gen_sounds()
    print("assets generated")


if __name__ == "__main__":
    main()
