#!/usr/bin/env python3
"""Generate a 1024x1024 app icon for the DSH launcher (stdlib only).

Draws a dark rounded-rectangle tile with a bold white "D" (bar + bowl),
rendered at 4x and box-downsampled for anti-aliasing, then writes a PNG.
"""
import struct
import zlib

SIZE = 1024
SS = 4  # supersampling factor
W = SIZE * SS

# ---- colors ----
BG_TOP = (27, 42, 74)      # #1B2A4A
BG_BOTTOM = (8, 13, 26)     # #080D1A
WHITE = (245, 247, 250)     # #F5F7FA

# ---- "D" geometry (in 1024-space) ----
BAR_X0, BAR_X1 = 168, 344
BAR_Y0, BAR_Y1 = 168, 856
BOWL_CX, BOWL_CY = 606, 512
BOWL_OUTER, BOWL_INNER = 344, 196
RADIUS = 190  # tile corner radius


def in_bar(x, y):
    return BAR_X0 <= x <= BAR_X1 and BAR_Y0 <= y <= BAR_Y1


def in_bowl(x, y):
    dx, dy = x - BOWL_CX, y - BOWL_CY
    d2 = dx * dx + dy * dy
    return BOWL_INNER * BOWL_INNER <= d2 <= BOWL_OUTER * BOWL_OUTER


def in_d(x, y):
    return in_bar(x, y) or in_bowl(x, y)


def tile_alpha(x, y):
    """Distance-based anti-aliased rounded-rect corner alpha (0..1)."""
    cx = min(max(x, RADIUS), SIZE - RADIUS)
    cy = min(max(y, RADIUS), SIZE - RADIUS)
    d = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5
    if d <= RADIUS - 1.5:
        return 1.0
    if d >= RADIUS + 1.5:
        return 0.0
    return (RADIUS + 1.5 - d) / 3.0


def lerp(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


# ---- render at 4x ----
px = bytearray()
for sy in range(W):
    row = bytearray()
    for sx in range(W):
        x, y = sx / SS, sy / SS
        t = y / SIZE
        bg = lerp(BG_TOP, BG_BOTTOM, t)
        col = WHITE if in_d(x, y) else bg
        a = tile_alpha(x, y)
        row += bytes((col[0], col[1], col[2], round(255 * a)))
    px += row

# ---- box downsample 4x -> 1024 ----
out = bytearray()
for y in range(SIZE):
    row = bytearray()
    for x in range(SIZE):
        r = g = b = a = 0
        for dy in range(SS):
            base = ((y * SS + dy) * W + x * SS) * 4
            for dx in range(SS):
                i = base + dx * 4
                r += px[i]
                g += px[i + 1]
                b += px[i + 2]
                a += px[i + 3]
        n = SS * SS
        row += bytes((r // n, g // n, b // n, a // n))
    out += row

# ---- write PNG ----
def chunk(tag, data):
    return (struct.pack(">I", len(data)) + tag + data
            + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF))

ihdr = struct.pack(">IIBBBBB", SIZE, SIZE, 8, 6, 0, 0, 0)
raw = b"".join(
    b"\x00" + bytes(out[y * SIZE * 4:(y + 1) * SIZE * 4])
    for y in range(SIZE)
)
png = (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr)
       + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))

with open("icon-1024.png", "wb") as f:
    f.write(png)
print("wrote icon-1024.png")
