"""Draws the BALL LOCK app icon (1024x1024, opaque PNG) into the asset catalog.

    python tools/make_icon.py

Needs Pillow. The look follows the in-game dial: night-blue vault, metal padlock ring with the
shackle on top, glowing keyhole, balls on the ring and the cyan needle.
"""
import math
import os
from PIL import Image, ImageDraw, ImageFilter

S = 2048  # drawn at 2x, then downsampled for smooth edges
OUT = os.path.join(os.path.dirname(__file__), "..", "App", "Resources", "Assets.xcassets", "AppIcon.appiconset")


def hexc(v, a=255):
    return ((v >> 16) & 255, (v >> 8) & 255, v & 255, a)


def radial(size, center, radius, stops):
    """Radial gradient image; stops = [(t, (r,g,b,a)), ...]."""
    img = Image.new("RGBA", (size, size))
    px = img.load()
    cx, cy = center
    for y in range(size):
        for x in range(size):
            t = min(1.0, math.hypot(x - cx, y - cy) / radius)
            for (t0, c0), (t1, c1) in zip(stops, stops[1:]):
                if t <= t1:
                    k = (t - t0) / (t1 - t0) if t1 > t0 else 0
                    px[x, y] = tuple(int(c0[i] + (c1[i] - c0[i]) * k) for i in range(4))
                    break
    return img


def glow(base, draw_fn, blur, strength=1):
    layer = Image.new("RGBA", base.size, (0, 0, 0, 0))
    draw_fn(ImageDraw.Draw(layer))
    layer = layer.filter(ImageFilter.GaussianBlur(blur))
    for _ in range(strength):
        base.alpha_composite(layer)


def main():
    small = 512  # gradients are slow per pixel: draw them small and scale up
    bg = radial(small, (small * 0.5, small * 0.42), small * 0.78,
                [(0, hexc(0x14245A)), (0.55, hexc(0x07102A)), (1, hexc(0x02040C))]).resize((S, S), Image.BICUBIC)
    img = bg

    # Neon light leaking in from the corners (red left, blue right).
    glow(img, lambda d: d.ellipse((-S * 0.45, -S * 0.45, S * 0.45, S * 0.45), fill=hexc(0xFF3A24, 110)), S * 0.12)
    glow(img, lambda d: d.ellipse((S * 0.55, -S * 0.45, S * 1.45, S * 0.45), fill=hexc(0x1F8DFF, 120)), S * 0.12)

    cx, cy = S / 2, S * 0.56
    r = S * 0.30  # ring radius (centre of the metal band)
    band = S * 0.075

    # Shackle: a thick metal U above the ring.
    sw = r * 0.62
    st = S * 0.07
    top = cy - r * 1.62
    def shackle(d, color, width):
        d.arc((cx - sw, top, cx + sw, top + sw * 2), 180, 360, fill=color, width=int(width))
        d.line((cx - sw + width / 2, top + sw, cx - sw + width / 2, cy - r * 0.6), fill=color, width=int(width))
        d.line((cx + sw - width / 2, top + sw, cx + sw - width / 2, cy - r * 0.6), fill=color, width=int(width))
    glow(img, lambda d: shackle(d, hexc(0x8FB8FF, 160), st * 1.3), S * 0.02)
    d = ImageDraw.Draw(img)
    shackle(d, hexc(0x9AA6BC), st)
    shackle(d, hexc(0xD8E0EE), st * 0.45)

    # Neon halo around the ring: red left half, blue right half.
    halo = r + band * 0.95
    glow(img, lambda d: d.arc((cx - halo, cy - halo, cx + halo, cy + halo), 90, 270, fill=hexc(0xFF3A24), width=int(S * 0.03)), S * 0.025, 2)
    glow(img, lambda d: d.arc((cx - halo, cy - halo, cx + halo, cy + halo), 270, 90, fill=hexc(0x1F8DFF), width=int(S * 0.03)), S * 0.025, 2)

    # Dial face.
    face_r = r + band / 2
    face = radial(small, (small / 2, small / 2), small / 2,
                  [(0, hexc(0x13265C)), (0.7, hexc(0x060C22)), (1, hexc(0x02040C))]).resize((int(face_r * 2),) * 2, Image.BICUBIC)
    mask = Image.new("L", face.size, 0)
    ImageDraw.Draw(mask).ellipse((0, 0, face.size[0] - 1, face.size[1] - 1), fill=255)
    img.paste(face, (int(cx - face_r), int(cy - face_r)), mask)

    # Metal band: layered rings, light on top, dark below.
    d = ImageDraw.Draw(img)
    for k, col in enumerate([0x4A5366, 0x8A95AA, 0xC6CFDD, 0xE4EBF6, 0xB3BDCD]):
        w = band * (1 - k * 0.17)
        rr = r
        d.ellipse((cx - rr - w / 2, cy - rr - w / 2, cx + rr + w / 2, cy + rr + w / 2), outline=hexc(col), width=int(max(2, w * 0.22)))
    d.ellipse((cx - r - band / 2, cy - r - band / 2, cx + r + band / 2, cy + r + band / 2), outline=hexc(0x2A3246), width=6)

    # Keyhole with a gold glow.
    kr = r * 0.17
    def keyhole(d, color):
        d.ellipse((cx - kr, cy - kr * 1.6, cx + kr, cy + kr * 0.4), fill=color)
        d.polygon([(cx - kr * 0.55, cy - kr * 0.2), (cx + kr * 0.55, cy - kr * 0.2), (cx + kr * 0.9, cy + kr * 1.9), (cx - kr * 0.9, cy + kr * 1.9)], fill=color)
    glow(img, lambda d: keyhole(d, hexc(0xFFC83A, 230)), S * 0.03, 2)
    keyhole(ImageDraw.Draw(img), hexc(0x1A1204))

    # Balls on the ring (dial angle 0 = top, clockwise).
    def ball(angle_deg, color, light):
        a = math.radians(angle_deg)
        bx, by = cx + r * math.sin(a), cy - r * math.cos(a)
        br = band * 0.62
        glow(img, lambda d: d.ellipse((bx - br * 1.5, by - br * 1.5, bx + br * 1.5, by + br * 1.5), fill=hexc(color, 200)), S * 0.018)
        d = ImageDraw.Draw(img)
        d.ellipse((bx - br, by - br, bx + br, by + br), fill=hexc(color))
        d.ellipse((bx - br * 0.55, by - br * 0.7, bx + br * 0.05, by - br * 0.1), fill=hexc(light, 220))
    ball(-62, 0xFF4D3A, 0xFFC2B8)
    ball(38, 0xFFC83A, 0xFFF3C4)
    ball(118, 0x38E1FF, 0xD6F8FF)
    ball(205, 0xFF4D3A, 0xFFC2B8)

    # Needle sweeping towards the gold ball, with a fading trail.
    na = math.radians(24)
    for i in range(14, 0, -1):
        a = na - math.radians(i * 2.2)
        alpha = int(150 * (1 - i / 15))
        x1, y1 = cx + r * 0.25 * math.sin(a), cy - r * 0.25 * math.cos(a)
        x2, y2 = cx + (r + band * 0.2) * math.sin(a), cy - (r + band * 0.2) * math.cos(a)
        glow(img, lambda d: d.line((x1, y1, x2, y2), fill=hexc(0x38E1FF, alpha), width=int(S * 0.012)), S * 0.006)
    x1, y1 = cx + r * 0.22 * math.sin(na), cy - r * 0.22 * math.cos(na)
    x2, y2 = cx + (r + band * 0.35) * math.sin(na), cy - (r + band * 0.35) * math.cos(na)
    glow(img, lambda d: d.line((x1, y1, x2, y2), fill=hexc(0x38E1FF), width=int(S * 0.03)), S * 0.015, 2)
    ImageDraw.Draw(img).line((x1, y1, x2, y2), fill=hexc(0xE8FCFF), width=int(S * 0.016))

    out = img.convert("RGB").resize((1024, 1024), Image.LANCZOS)
    os.makedirs(OUT, exist_ok=True)
    out.save(os.path.join(OUT, "AppIcon.png"), optimize=True)
    with open(os.path.join(OUT, "Contents.json"), "w") as f:
        f.write('{\n  "images" : [\n    {\n      "filename" : "AppIcon.png",\n      "idiom" : "universal",\n'
                '      "platform" : "ios",\n      "size" : "1024x1024"\n    }\n  ],\n'
                '  "info" : {\n    "author" : "xcode",\n    "version" : 1\n  }\n}\n')
    with open(os.path.join(OUT, "..", "Contents.json"), "w") as f:
        f.write('{\n  "info" : {\n    "author" : "xcode",\n    "version" : 1\n  }\n}\n')


if __name__ == "__main__":
    main()
