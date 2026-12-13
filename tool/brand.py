"""Draws every LeDark logo file from one set of numbers.

    python tool/brand.py

Writes brand/ (SVG and PNG for design and print), the Android and iOS app
icons, and the invite page's logo and preview image. Needs Pillow, fontTools.
"""
import importlib.util
import json
import sys
from pathlib import Path


class _PlainFontTools:
    """Use fontTools' .py files: Smart App Control blocks its compiled ones."""

    @staticmethod
    def find_spec(name, path=None, target=None):
        if name.startswith("fontTools.") and path:
            f = Path(list(path)[0]) / (name.rsplit(".", 1)[1] + ".py")
            if f.exists():
                return importlib.util.spec_from_file_location(name, f)
        return None


sys.meta_path.insert(0, _PlainFontTools)

from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
BRAND, RES, FONTS = ROOT / "brand", ROOT / "android/app/src/main/res", ROOT / "assets/fonts"

NIGHT, BONE, EMBER, EMBER_LIT = "#07060A", "#F2EDE6", "#B32A38", "#D4424F"

# The Eclipse mark, measured in moon radii from the moon's centre.
SHADOW_X, SHADOW_R = 0.52, 0.86
DOT_X, DOT_Y, DOT_R = 0.503, -0.501, 0.11
TIP_X = (1 - SHADOW_R**2 + SHADOW_X**2) / (2 * SHADOW_X)
TIP_Y = (1 - TIP_X**2) ** 0.5
MARK_RIGHT = DOT_X + DOT_R          # the dot reaches further right than the tips
TRACK = -0.03                       # letter spacing of the name, in ems
ICON_R, ICON_X = 0.3725, 0.58       # in an app icon: radius and centre, per side


def moon_path(cx, cy, r):
    n = lambda v: f"{v:.3f}".rstrip("0").rstrip(".")
    x, y0, y1 = n(cx + TIP_X * r), n(cy - TIP_Y * r), n(cy + TIP_Y * r)
    return f"M{x},{y0}A{n(r)},{n(r)} 0 1 0 {x},{y1}A{n(SHADOW_R*r)},{n(SHADOW_R*r)} 0 0 1 {x},{y0}Z"


def dot(cx, cy, r):
    return cx + DOT_X * r, cy + DOT_Y * r, DOT_R * r


def mark_svg(cx, cy, r, moon, ember):
    x, y, d = dot(cx, cy, r)
    return (f'<path fill="{moon}" d="{moon_path(cx, cy, r)}"/>'
            f'<circle fill="{ember}" cx="{x:.2f}" cy="{y:.2f}" r="{d:.2f}"/>')


def outline(parts, size, x, y, track=0):
    """Text as one path, baseline at y. Returns (path, width)."""
    pen_out, start = [], x
    for text, file in parts:
        f = TTFont(FONTS / file)
        glyphs, cmap, k = f.getGlyphSet(), f.getBestCmap(), size / f["head"].unitsPerEm
        for ch in text:
            g = cmap[ord(ch)]
            p = SVGPathPen(glyphs, ntos=lambda v: f"{v:.2f}".rstrip("0").rstrip("."))
            glyphs[g].draw(TransformPen(p, (k, 0, 0, -k, x, y)))
            pen_out.append(p.getCommands())
            x += f["hmtx"][g][0] * k + track * size
    return "".join(pen_out), x - start - track * size


NAME = [("Le", "BodoniModa-Italic.ttf"), ("Dark", "BodoniModa-Bold.ttf")]
TAG = [("What you watch after dark.", "BodoniModa-Italic.ttf")]


def svg(name, w, h, body, title="LeDark", bg=None):
    rect = f'<rect width="{w:g}" height="{h:g}" fill="{bg}"/>' if bg else ""
    text = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w:g} {h:g}" role="img">'
            f"<title>{title}</title>{rect}{body}</svg>\n")
    (BRAND / name).write_text(text, encoding="utf-8")
    return text


def logos():
    for suffix, ink in (("", BONE), ("-on-bone", NIGHT)):
        svg(f"mark{suffix}.svg", 180, 220, mark_svg(110, 110, 100, ink, EMBER))
        d, w = outline(NAME, 110, 4, 100, TRACK)
        svg(f"wordmark{suffix}.svg", round(w) + 8, 130, f'<path fill="{ink}" d="{d}"/>')
        d, w = outline(NAME, 96, 168, 104, TRACK)
        svg(f"logo-horizontal{suffix}.svg", round(168 + w) + 6, 140,
            mark_svg(70, 70, 66, ink, EMBER) + f'<path fill="{ink}" d="{d}"/>')
        _, w = outline(NAME, 92, 0, 0, TRACK)
        d, _ = outline(NAME, 92, (320 - w) / 2, 272, TRACK)
        cx = 160 - (MARK_RIGHT - 1) / 2 * 80
        svg(f"logo-stacked{suffix}.svg", 320, 292,
            mark_svg(cx, 86, 80, ink, EMBER) + f'<path fill="{ink}" d="{d}"/>')
    d, w = outline(NAME, 96, 168, 84, TRACK)
    t, _ = outline(TAG, 27, 172, 130)
    svg("logo-tagline.svg", round(168 + w) + 6, 144,
        mark_svg(70, 72, 66, BONE, EMBER) + f'<path fill="{BONE}" d="{d}"/><path fill="#9C95A5" d="{t}"/>',
        "LeDark. What you watch after dark.")
    svg("mark-mono.svg", 180, 220, mark_svg(110, 110, 100, "currentColor", "currentColor"))
    svg("app-icon.svg", 1024, 1024, mark_svg(ICON_X * 1024, 512, ICON_R * 1024, BONE, EMBER_LIT), bg=NIGHT)


def draw_mark(size, r, cx, cy, moon=BONE, ember=EMBER_LIT, bg=NIGHT):
    """The mark as an image: 8x oversampled for small sizes, 2x for large."""
    k = 8 if size <= 256 else 2
    S = size * k
    cx, cy, r = cx * k, cy * k, r * k
    m = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(m)
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=255)
    sx, sr = cx + SHADOW_X * r, SHADOW_R * r
    d.ellipse((sx - sr, cy - sr, sx + sr, cy + sr), fill=0)
    e = Image.new("L", (S, S), 0)
    x, y, q = dot(cx, cy, r)
    ImageDraw.Draw(e).ellipse((x - q, y - q, x + q, y + q), fill=255)
    out = Image.new("RGBA", (size, size), bg or (0, 0, 0, 0))
    for mask, colour in ((m, moon), (e, ember)):
        out.paste(Image.new("RGBA", (size, size), colour), (0, 0), mask.resize((size, size), Image.LANCZOS))
    return out


def icon(size):
    return draw_mark(size, ICON_R * size, ICON_X * size, size / 2).convert("RGB")


def vector(name, view, cx, cy, r, moon, ember, dp):
    x, y, q = dot(cx, cy, r)
    circle = f"M{x-q:.3f},{y:.3f}a{q:.3f},{q:.3f} 0 1 0 {2*q:.3f},0a{q:.3f},{q:.3f} 0 1 0 {-2*q:.3f},0Z"
    (RES / "drawable").mkdir(exist_ok=True)
    (RES / "drawable" / name).write_text(f'''<?xml version="1.0" encoding="utf-8"?>
<!-- Drawn by tool/brand.py -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="{dp}dp" android:height="{dp}dp"
    android:viewportWidth="{view}" android:viewportHeight="{view}">
    <path android:fillColor="{moon}" android:pathData="{moon_path(cx, cy, r)}" />
    <path android:fillColor="{ember}" android:pathData="{circle}" />
</vector>
''', encoding="utf-8")


def android():
    for d, px in (("mdpi", 48), ("hdpi", 72), ("xhdpi", 96), ("xxhdpi", 144), ("xxxhdpi", 192)):
        icon(px).save(RES / f"mipmap-{d}" / "ic_launcher.png", optimize=True)
    # Adaptive icon: 108dp canvas, of which the middle 72dp is always visible.
    at = lambda f: 18 + f * 72
    vector("ic_launcher_foreground.xml", 108, at(ICON_X), 54, ICON_R * 72, BONE, EMBER_LIT, 108)
    vector("ic_launcher_monochrome.xml", 108, at(ICON_X), 54, ICON_R * 72, "#FFFFFF", "#FFFFFF", 108)
    vector("ic_stat_ledark.xml", 24, 13.9, 12, 10, "#FFFFFF", "#FFFFFF", 24)
    vector("splash_mark.xml", 100, 59.7, 50, 48, BONE, EMBER_LIT, 120)


def ios():
    folder = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    for i in json.loads((folder / "Contents.json").read_text())["images"]:
        if "filename" in i:
            px = round(float(i["size"].split("x")[0]) * int(i["scale"][0]))
            icon(px).save(folder / i["filename"], optimize=True)


def type_row(im, x, y, parts, size, fill, track=0):
    d = ImageDraw.Draw(im)
    for text, file in parts:
        f = ImageFont.truetype(str(FONTS / file), size)
        for ch in text if track else [text]:
            d.text((x, y), ch, font=f, fill=fill, anchor="ls")
            x += f.getlength(ch) + track * size
    return x - track * size


def png():
    icon(1024).save(BRAND / "app-icon-1024.png", optimize=True)
    icon(512).save(BRAND / "app-icon-play-512.png", optimize=True)
    draw_mark(1024, 480, 597, 512, ember=EMBER, bg=None).save(BRAND / "mark-1024.png", optimize=True)

    def banner(w, h, r, size, tag):
        im = Image.new("RGB", (w, h), NIGHT)
        name = sum(ImageFont.truetype(str(FONTS / f), size).getlength(t) for t, f in NAME) + 5 * TRACK * size
        gap = r * 0.75
        x = (w - (r * (1 + MARK_RIGHT) + gap + name)) / 2
        m = draw_mark(2 * r + 8, r, r + 4, r + 4, ember=EMBER, bg=None)
        im.paste(m, (round(x) - 4, round(h / 2 - r) - 4), m)
        tx = x + r * (1 + MARK_RIGHT) + gap
        type_row(im, tx, h / 2 + size * 0.2, NAME, size, BONE, TRACK)
        type_row(im, tx + size * 0.04, h / 2 + size * 0.2 + tag * 1.75, TAG, tag, "#A8A1A0")
        return im
    banner(1024, 500, 112, 163, 44).save(BRAND / "play-feature-1024x500.png", optimize=True)
    banner(1500, 500, 112, 163, 44).save(BRAND / "social-banner-1500x500.png", optimize=True)


def site():
    (ROOT / "site/logo.svg").write_text((BRAND / "logo-horizontal.svg").read_text(encoding="utf-8"), encoding="utf-8")
    (ROOT / "site/icon.svg").write_text((BRAND / "app-icon.svg").read_text(encoding="utf-8"), encoding="utf-8")
    im = Image.new("RGB", (1200, 630), NIGHT)
    big = draw_mark(440, 190, 200, 220, ember=EMBER, bg=None)
    im.paste(big, (800, 60), big)
    type_row(im, 80, 130, NAME, 68, BONE, TRACK)
    for i, line in enumerate(("You’re invited", "to a dark night")):
        type_row(im, 76, 310 + i * 96, [(line, "BodoniModa-Bold.ttf")], 88, BONE)
    type_row(im, 80, 540, [("Swipe together. Watch what you both want.", "BodoniModa-Italic.ttf")], 34, "#B9B2B0")
    im.save(ROOT / "site/invite.png", optimize=True)


if __name__ == "__main__":
    BRAND.mkdir(exist_ok=True)
    for f in (logos, android, ios, png, site):
        f()
    print("wrote", ", ".join(sorted(p.name for p in BRAND.iterdir())))
