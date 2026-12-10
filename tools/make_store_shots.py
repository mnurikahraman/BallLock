"""Frames raw simulator screenshots into App Store screenshots (6.9", 1320 x 2868).

Each output has a Turkish headline on a neon night-blue background and the
screenshot below it in a rounded frame. Needs Pillow.

Usage: python tools/make_store_shots.py <shots_dir> <out_dir>
"""
import pathlib
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = pathlib.Path(__file__).resolve().parent.parent
FONT = ROOT / "App" / "Resources" / "Fonts" / "Oswald-Bold.ttf"
W, H = 1320, 2868

# (source screenshot, headline, sub-headline)
SHOTS = [
    ("04-game", "İBRE TOPA GELİNCE", "DOKUN, PATLAT!"),
    ("06-specials", "ÖZEL TOPLAR", "Altın, buz, çift ve bomba"),
    ("08-boss", "BOSS KİLİTLERİ", "Dönen çembere meydan oku"),
    ("09-theme", "HER 10 LEVELDE", "YENİ BİR KASA"),
    ("03-daily-menu", "GÜNLÜK KİLİT", "Her gün yeni kilit, serini koru"),
    ("17-leaderboard", "LİDER TABLOSU", "Dünyayla yarış"),
    ("12-cleared", "KİLİDİ AÇ", "Yıldızları topla, rekoru kır"),
]


def background() -> Image.Image:
    img = Image.new("RGB", (W, H), "#070C22")
    glow = Image.new("RGB", (W, H), "#070C22")
    d = ImageDraw.Draw(glow)
    d.ellipse((-300, -500, W + 300, 1300), fill="#1D47B8")
    d.ellipse((200, 2100, W + 500, 3300), fill="#0E5C8A")
    return Image.blend(img, glow.filter(ImageFilter.GaussianBlur(260)), 0.9)


def rounded(shot: Image.Image, radius: int) -> Image.Image:
    mask = Image.new("L", shot.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, *shot.size), radius, fill=255)
    out = Image.new("RGBA", shot.size)
    out.paste(shot, (0, 0), mask)
    return out


def centered(draw: ImageDraw.ImageDraw, y: int, text: str, font: ImageFont.FreeTypeFont, fill: str, glow: str | None = None):
    w = draw.textlength(text, font=font)
    x = (W - w) / 2
    if glow:
        draw.text((x, y), text, font=font, fill=fill, stroke_width=4, stroke_fill=glow)
    else:
        draw.text((x, y), text, font=font, fill=fill)


def frame(src: pathlib.Path, title: str, sub: str) -> Image.Image:
    img = background()
    draw = ImageDraw.Draw(img)
    big = ImageFont.truetype(str(FONT), 128)
    small = ImageFont.truetype(str(FONT), 76)
    centered(draw, 150, title, big, "#FFD23F", "#7A3A00")
    centered(draw, 320, sub, small, "#F2F6FF")

    shot = Image.open(src).convert("RGB")
    scale = 0.74
    sw, sh = int(W * scale), int(H * scale)
    shot = shot.resize((sw, sh), Image.LANCZOS)
    x, y = (W - sw) // 2, 520

    # Soft cyan glow and a thin bezel behind the screenshot.
    halo = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(halo).rounded_rectangle((x - 18, y - 18, x + sw + 18, y + sh + 18), 110, fill=(56, 225, 255, 120))
    img.paste(halo.filter(ImageFilter.GaussianBlur(40)), (0, 0), halo.filter(ImageFilter.GaussianBlur(40)))
    ImageDraw.Draw(img).rounded_rectangle((x - 10, y - 10, x + sw + 10, y + sh + 10), 104, fill="#A8CBFF")
    framed = rounded(shot, 96)
    img.paste(framed, (x, y), framed)
    return img


def main() -> None:
    shots, out = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)
    for i, (name, title, sub) in enumerate(SHOTS, 1):
        src = shots / f"{name}.png"
        if not src.exists():
            print(f"skip (missing): {src}")
            continue
        dst = out / f"{i:02d}-{name}.png"
        frame(src, title, sub).save(dst, optimize=True)
        print(f"wrote {dst}")


if __name__ == "__main__":
    main()
