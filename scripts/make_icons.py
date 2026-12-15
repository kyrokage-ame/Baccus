#!/usr/bin/env python3
import json
import os
import shutil
import sys

import numpy as np
from PIL import Image, ImageDraw

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
icons_dir = os.path.join(root, "icons")
dark_top = (6, 11, 24)
dark_bottom = (11, 30, 58)
manifest = []

variants = ("dark", "white", "blue", "mono", "black")
variant_bg = {
    "white": (255, 255, 255),
    "blue": (0, 96, 223),
    "mono": (255, 255, 255),
    "black": (0, 0, 0),
}


def find_source():
    candidates = []
    if len(sys.argv) > 1:
        candidates.append(sys.argv[1])
    if os.environ.get("BACCUS_ICON_SOURCE"):
        candidates.append(os.environ["BACCUS_ICON_SOURCE"])
    candidates += [
        os.path.join(icons_dir, "source.jpg"),
        os.path.expanduser("~/workspace/user/files/4948_0_3d1k.png"),
        os.path.join(root, "icon-source.jpg"),
        os.path.join(root, "icon-source.png"),
    ]
    for path in candidates:
        if path and os.path.isfile(path):
            return path
    raise SystemExit("icon source not found: pass a path or set BACCUS_ICON_SOURCE")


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


def white_glyph(glyph):
    out = Image.new("RGBA", glyph.size, (255, 255, 255, 0))
    out.putalpha(glyph.getchannel("A"))
    return out


def mono_glyph(glyph):
    gray = glyph.convert("RGB").convert("L").point(lambda v: int(v * 0.55))
    out = Image.merge("RGB", (gray, gray, gray)).convert("RGBA")
    out.putalpha(glyph.getchannel("A"))
    return out


def variant_glyph(glyph, variant):
    if variant in ("blue", "black"):
        return white_glyph(glyph)
    if variant == "mono":
        return mono_glyph(glyph)
    return glyph


def fit(glyph, size, height_ratio):
    target_h = max(1, round(size * height_ratio))
    target_w = max(1, round(glyph.width * target_h / glyph.height))
    if target_w > size:
        target_w = size
        target_h = max(1, round(glyph.height * target_w / glyph.width))
    return glyph.resize((target_w, target_h), Image.LANCZOS)


def paste_center(canvas, glyph):
    x = (canvas.width - glyph.width) // 2
    y = (canvas.height - glyph.height) // 2
    canvas.alpha_composite(glyph, (x, y))
    return canvas


def transparent(glyph, size, ratio=0.94):
    return paste_center(Image.new("RGBA", (size, size), (0, 0, 0, 0)), fit(glyph, size, ratio))


def dark_canvas(size):
    y = np.linspace(0.0, 1.0, size)[:, None, None]
    top = np.array(dark_top, dtype=np.float64)[None, None, :]
    bottom = np.array(dark_bottom, dtype=np.float64)[None, None, :]
    grad = np.repeat(top * (1.0 - y) + bottom * y, size, axis=1).astype(np.uint8)
    return Image.fromarray(grad, "RGB").convert("RGBA")


def variant_canvas(variant, size):
    if variant == "dark":
        return dark_canvas(size)
    return Image.new("RGBA", (size, size), variant_bg[variant] + (255,))


def tile(glyph, variant, size, ratio, rounded=False):
    canvas = variant_canvas(variant, size)
    if rounded:
        inset = round(size * 0.09)
        mask = Image.new("L", (size, size), 0)
        ImageDraw.Draw(mask).rounded_rectangle(
            [inset, inset, size - inset - 1, size - inset - 1],
            radius=round(size * 0.185), fill=255)
        out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        out.paste(canvas, (0, 0), mask)
        canvas = out
        ratio = ratio * 0.82
    return paste_center(canvas, fit(variant_glyph(glyph, variant), size, ratio))


def save(img, rel, kind):
    path = os.path.join(root, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)
    manifest.append({"file": rel, "width": img.width, "height": img.height,
                     "mode": img.mode, "kind": kind})
    return path


def write_text(rel, text, kind):
    path = os.path.join(root, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)
    manifest.append({"file": rel, "kind": kind})


def adaptive_xml(name):
    return ('<?xml version="1.0" encoding="utf-8"?>\n'
            '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
            '    <background android:drawable="@mipmap/%s_background"/>\n'
            '    <foreground android:drawable="@mipmap/%s_foreground"/>\n'
            '</adaptive-icon>\n' % (name, name))


def main():
    source = find_source()
    os.makedirs(icons_dir, exist_ok=True)
    kept = os.path.join(icons_dir, "source.jpg")
    if os.path.abspath(source) != os.path.abspath(kept):
        shutil.copyfile(source, kept)
    glyph = cutout(source)
    save(glyph, "icons/glyph.png", "transparent-trimmed")

    save(transparent(glyph, 1024), "icon.png", "transparent")
    save(transparent(glyph, 512), "platform/desktop/icon.png", "transparent")
    for rel in ("extensions/framework/welcome/icon.png",
                "extensions/framework/welcome-extension/icon.png",
                "platform/android/assets/welcome/icon.png",
                "platform/ios/Resources/welcome/icon.png"):
        save(transparent(glyph, 256, 0.88), rel, "welcome")

    for variant in variants:
        save(tile(glyph, variant, 1024, 0.78).convert("RGB"),
             "icons/variants/%s-1024.png" % variant, "variant")
        save(tile(glyph, variant, 512, 0.78).convert("RGB"),
             "icons/variants/%s-512.png" % variant, "variant")

    ios_sizes = {
        "AppIcon1024.png": 1024,
        "AppIcon60x60@3x.png": 180,
        "AppIcon60x60@2x.png": 120,
        "AppIcon40x40@3x.png": 120,
        "AppIcon40x40@2x.png": 80,
        "AppIcon29x29@3x.png": 87,
        "AppIcon29x29@2x.png": 58,
        "AppIcon76x76.png": 76,
        "AppIcon76x76@2x.png": 152,
        "AppIcon83.5x83.5@2x.png": 167,
    }
    for name, size in ios_sizes.items():
        img = tile(glyph, "dark", size, 0.78).convert("RGB")
        save(img, os.path.join("icons/ios", name), "ios-opaque")
        save(img, os.path.join("platform/ios/Resources", name), "ios-opaque")
    for variant in variants:
        label = variant.capitalize()
        for name, size in ios_sizes.items():
            alt = name.replace("AppIcon", "AppIcon" + label, 1)
            img = tile(glyph, variant, size, 0.78).convert("RGB")
            save(img, os.path.join("icons/ios", alt), "ios-alternate-" + variant)
            save(img, os.path.join("platform/ios/Resources", alt),
                 "ios-alternate-" + variant)

    densities = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}
    for base in ("icons/android/res", "platform/android/res"):
        for name, scale in densities.items():
            legacy = round(48 * scale)
            adaptive = round(108 * scale)
            for variant in variants:
                suffix = "" if variant == "dark" else "_" + variant
                save(tile(glyph, variant, legacy, 0.72).convert("RGB"),
                     "%s/mipmap-%s/ic_launcher%s.png" % (base, name, suffix),
                     "android-legacy-" + variant)
                save(tile(glyph, variant, legacy, 0.72).convert("RGB"),
                     "%s/mipmap-%s/ic_launcher%s_round.png" % (base, name, suffix),
                     "android-round-" + variant)
                save(transparent(variant_glyph(glyph, variant), adaptive, 50.0 / 108.0),
                     "%s/mipmap-%s/ic_launcher%s_foreground.png" % (base, name, suffix),
                     "android-adaptive-foreground-" + variant)
                save(variant_canvas(variant, adaptive).convert("RGB"),
                     "%s/mipmap-%s/ic_launcher%s_background.png" % (base, name, suffix),
                     "android-adaptive-background-" + variant)
            save(tile(glyph, "dark", legacy, 0.72).convert("RGB"),
                 "%s/mipmap-%s/ic_launcher_dark.png" % (base, name),
                 "android-legacy-dark")
            save(tile(glyph, "dark", legacy, 0.72).convert("RGB"),
                 "%s/mipmap-%s/ic_launcher_dark_round.png" % (base, name),
                 "android-round-dark")
            save(transparent(glyph, adaptive, 50.0 / 108.0),
                 "%s/mipmap-%s/ic_launcher_dark_foreground.png" % (base, name),
                 "android-adaptive-foreground-dark")
            save(dark_canvas(adaptive).convert("RGB"),
                 "%s/mipmap-%s/ic_launcher_dark_background.png" % (base, name),
                 "android-adaptive-background-dark")
        for variant in variants:
            suffix = "" if variant == "dark" else "_" + variant
            for round_suffix in ("", "_round"):
                write_text("%s/mipmap-anydpi-v26/ic_launcher%s%s.xml"
                           % (base, suffix, round_suffix),
                           adaptive_xml("ic_launcher" + suffix),
                           "android-adaptive-xml-" + variant)
        for round_suffix in ("", "_round"):
            write_text("%s/mipmap-anydpi-v26/ic_launcher_dark%s.xml"
                       % (base, round_suffix),
                       adaptive_xml("ic_launcher_dark"),
                       "android-adaptive-xml-dark")

    for base in (16, 32, 128, 256, 512):
        save(tile(glyph, "dark", base, 0.86, rounded=True),
             "icons/macos/Baccus.iconset/icon_%dx%d.png" % (base, base), "macos")
        save(tile(glyph, "dark", base * 2, 0.86, rounded=True),
             "icons/macos/Baccus.iconset/icon_%dx%d@2x.png" % (base, base), "macos")
    try:
        icns_path = os.path.join(icons_dir, "macos/Baccus.icns")
        tile(glyph, "dark", 1024, 0.86, rounded=True).save(icns_path)
        manifest.append({"file": "icons/macos/Baccus.icns", "kind": "macos-icns"})
    except Exception as exc:
        print("icns skipped:", exc)

    ico_sizes = [16, 20, 24, 32, 40, 48, 64, 128, 256]
    for size in ico_sizes:
        ratio = 0.98 if size <= 32 else 0.94
        save(transparent(glyph, size, ratio),
             "icons/windows/baccus-%d.png" % size, "windows-png")
    ico_path = os.path.join(icons_dir, "windows/baccus.ico")
    transparent(glyph, 256).save(ico_path, sizes=[(s, s) for s in ico_sizes])
    manifest.append({"file": "icons/windows/baccus.ico", "kind": "windows-ico",
                     "sizes": ico_sizes})

    for size in (16, 22, 24, 32, 48, 64, 128, 256, 512):
        ratio = 0.98 if size <= 32 else 0.94
        save(transparent(glyph, size, ratio),
             "icons/linux/hicolor/%dx%d/apps/baccus.png" % (size, size), "linux")

    with open(os.path.join(icons_dir, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump({"source": "icons/source.jpg", "glyph": "icons/glyph.png",
                   "glyph_width": glyph.width, "glyph_height": glyph.height,
                   "variants": list(variants),
                   "files": manifest}, f, ensure_ascii=False, indent=1)
    print("icons ok", len(manifest), "glyph", glyph.width, glyph.height)


if __name__ == "__main__":
    main()
