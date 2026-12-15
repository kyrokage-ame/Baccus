#!/usr/bin/env python3
import os
from collections import deque
from PIL import Image

ROOT = os.path.dirname(os.path.abspath(__file__))
SRC = os.environ.get("BACCUS_ICON_SRC",
                     os.path.expanduser("~/workspace/user/files/4948_0_3d1k.png"))
RES = os.path.join(ROOT, "Resources")

im = Image.open(SRC).convert("RGB")
w, h = im.size
px = im.load()

def is_white(x, y):
    r, g, b = px[x, y]
    return min(r, g, b) > 232 and max(r, g, b) - min(r, g, b) < 18

alpha = Image.new("L", (w, h), 255)
ap = alpha.load()
seen = bytearray(w * h)
queue = deque()
for x in range(w):
    for y in (0, h - 1):
        if is_white(x, y) and not seen[y * w + x]:
            seen[y * w + x] = 1
            queue.append((x, y))
for y in range(h):
    for x in (0, w - 1):
        if is_white(x, y) and not seen[y * w + x]:
            seen[y * w + x] = 1
            queue.append((x, y))
while queue:
    x, y = queue.popleft()
    ap[x, y] = 0
    for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
        if 0 <= nx < w and 0 <= ny < h and not seen[ny * w + nx] and is_white(nx, ny):
            seen[ny * w + nx] = 1
            queue.append((nx, ny))

visited = bytearray(w * h)
for sy in range(h):
    for sx in range(w):
        if visited[sy * w + sx] or ap[sx, sy] == 0 or not is_white(sx, sy):
            continue
        component = []
        queue = deque([(sx, sy)])
        visited[sy * w + sx] = 1
        while queue:
            x, y = queue.popleft()
            component.append((x, y))
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if (0 <= nx < w and 0 <= ny < h and not visited[ny * w + nx]
                        and ap[nx, ny] != 0 and is_white(nx, ny)):
                    visited[ny * w + nx] = 1
                    queue.append((nx, ny))
        if len(component) > w * h // 200:
            for x, y in component:
                ap[x, y] = 0

for y in range(h):
    for x in range(w):
        if ap[x, y] == 255:
            near_clear = any(
                0 <= nx < w and 0 <= ny < h and ap[nx, ny] == 0
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)))
            if near_clear:
                r, g, b = px[x, y]
                whiteness = min(r, g, b)
                if whiteness > 200:
                    ap[x, y] = max(0, min(255, (255 - whiteness) * 255 // 55))

rgba = im.convert("RGBA")
rgba.putalpha(alpha)
bbox = alpha.getbbox()
trimmed = rgba.crop(bbox)
trimmed.save(os.path.join(ROOT, "b-transparent.png"))
print("trimmed", trimmed.size, "from", (w, h), "bbox", bbox)

def make_icon(size):
    bg = Image.new("RGB", (size, size))
    bp = bg.load()
    top = (4, 10, 32)
    bottom = (0, 64, 112)
    for y in range(size):
        for x in range(size):
            t = (x + y) / max(1, 2 * size - 2)
            bp[x, y] = tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3))
    target = int(size * 0.86)
    scale = target / max(trimmed.size)
    nw = max(1, int(trimmed.size[0] * scale))
    nh = max(1, int(trimmed.size[1] * scale))
    glyph = trimmed.resize((nw, nh), Image.LANCZOS)
    bg.paste(glyph, ((size - nw) // 2, (size - nh) // 2), glyph)
    return bg

SIZES = {
    "AppIcon1024.png": 1024,
    "AppIcon60x60@2x.png": 120,
    "AppIcon60x60@3x.png": 180,
    "AppIcon76x76.png": 76,
    "AppIcon76x76@2x.png": 152,
    "AppIcon83.5x83.5@2x.png": 167,
    "AppIcon40x40@2x.png": 80,
    "AppIcon40x40@3x.png": 120,
    "AppIcon29x29@2x.png": 58,
    "AppIcon29x29@3x.png": 87,
}
os.makedirs(RES, exist_ok=True)
for name, size in SIZES.items():
    make_icon(size).save(os.path.join(RES, name))
    print(name, size)
