#!/usr/bin/env python3
import os
import sys

import numpy as np
from PIL import Image

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
targets = [
    os.path.join(root, "platform/android/assets/home/logo.png"),
    os.path.join(root, "extensions/framework/desktop-extension/logo.png"),
    os.path.join(root, "platform/ios/Resources/home/logo.png"),
]


def cutout(path):
    img = Image.open(path).convert("RGB")
    a = np.asarray(img).astype(np.float64)
    dist = np.sqrt(((255.0 - a) ** 2).sum(axis=2))
    alpha = np.clip((dist - 8.0) / 22.0, 0.0, 1.0)
    safe = np.maximum(alpha, 0.001)[..., None]
    rgb = np.clip((a - (1.0 - safe) * 255.0) / safe, 0, 255)
    rgba = np.dstack([rgb, alpha * 255.0]).astype(np.uint8)
    out = Image.fromarray(rgba, "RGBA")
    bbox = out.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    return out.crop(bbox)


def main():
    source = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
        root, "icons/source.jpg")
    size = int(sys.argv[2]) if len(sys.argv) > 2 else 512
    logo = cutout(source)
    scale = size / max(logo.width, logo.height)
    logo = logo.resize(
        (max(1, round(logo.width * scale)),
         max(1, round(logo.height * scale))),
        Image.LANCZOS)
    logo = logo.quantize(colors=256, method=Image.FASTOCTREE)
    for target in targets:
        os.makedirs(os.path.dirname(target), exist_ok=True)
        logo.save(target, optimize=True)
        print(target, logo.width, logo.height, os.path.getsize(target))


if __name__ == "__main__":
    main()
