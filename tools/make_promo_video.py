"""Builds a ~29 s App Store preview / promo video (886 x 1920, 30 fps, H.264 + AAC)
from real simulator footage: CI's gameplay.mp4 and screenshots.

Captions are drawn with Pillow (Oswald) and overlaid with ffmpeg; the soundtrack is a
simple synth loop generated here (no third-party audio). Needs ffmpeg, Pillow, numpy.

Usage: python tools/make_promo_video.py <ci_screenshots_dir> <out.mp4>
       (<ci_screenshots_dir> holds gameplay.mp4 and shots/)
"""
import pathlib
import subprocess
import sys
import tempfile
import wave

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = pathlib.Path(__file__).resolve().parent.parent
FONT = ROOT / "App" / "Resources" / "Fonts" / "Oswald-Bold.ttf"
W, H, FPS = 886, 1920, 30

GAMEPLAY_SECONDS = 17.4
# (caption, sub, start, end) over the gameplay clip.
GAME_CAPTIONS = [
    ("İBRE TOPA GELİNCE", "DOKUN!", 0.0, 4.0),
    ("TOPLARI PATLAT", "KİLİDİ AÇ!", 4.2, 9.0),
    ("MÜKEMMEL VURUŞ", "KOMBOLARI KATLA", 9.2, 14.0),
    ("HER LEVEL", "DAHA HIZLI", 14.2, 17.4),
]
# (screenshot, caption, sub, seconds) after the gameplay clip.
STILLS = [
    ("06-specials", "ÖZEL TOPLAR", "Altın · Buz · Çift · Bomba", 1.6),
    ("08-boss", "BOSS KİLİTLERİ", "Dönen çembere meydan oku", 1.6),
    ("09-theme", "YENİ KASALAR", "Her 10 levelde", 1.4),
    ("03-daily-menu", "GÜNLÜK KİLİT", "Her gün yeni, serini koru", 1.6),
    ("17-leaderboard", "LİDER TABLOSU", "Dünyayla yarış", 1.6),
]
INTRO = ("01-splash", 1.6)
OUTRO = ("02-menu", "BALL LOCK", "Hemen oyna!", 2.6)


def font(size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(FONT), size)


def fitted(d: ImageDraw.ImageDraw, text: str, size: int, max_w: int) -> ImageFont.FreeTypeFont:
    f = font(size)
    while d.textlength(text, font=f) > max_w and size > 30:
        size -= 4
        f = font(size)
    return f


def caption_png(path: pathlib.Path, title: str, sub: str, centered: bool = False) -> None:
    """Transparent overlay. Top captions cover the HUD with an opaque band; the centred
    variant (outro) darkens the whole frame."""
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    if centered:
        img.alpha_composite(Image.new("RGBA", (W, H), (4, 8, 28, 190)))
        ty, sy, big = H // 2 - 150, H // 2 + 10, 150
    else:
        band_h = 430
        band = Image.new("RGBA", (W, band_h), (0, 0, 0, 0))
        bd = ImageDraw.Draw(band)
        for y in range(band_h):
            a = 240 if y < 300 else int(240 * (1 - (y - 300) / (band_h - 300)))
            bd.line([(0, y), (W, y)], fill=(5, 10, 34, a))
        img.alpha_composite(band, (0, 0))
        ty, sy, big = 70, 192, 100
    d = ImageDraw.Draw(img)
    tf = fitted(d, title, big, W - 80)
    sf = fitted(d, sub, 60 if not centered else 64, W - 80)
    w = d.textlength(title, font=tf)
    d.text(((W - w) / 2, ty), title, font=tf, fill="#FFD23F", stroke_width=3, stroke_fill="#7A3A00")
    w = d.textlength(sub, font=sf)
    d.text(((W - w) / 2, sy), sub, font=sf, fill="#F2F6FF")
    img.save(path)


def soundtrack(path: pathlib.Path, seconds: float) -> None:
    """Upbeat synth loop: kick + hat + minor arpeggio + bass, 120 bpm, fades in and out."""
    sr = 44100
    n = int(seconds * sr)
    t = np.arange(n) / sr
    beat = 0.5
    out = np.zeros(n)
    # Kick on every beat, hat on off-beats.
    for k in range(int(seconds / beat) + 1):
        s = int(k * beat * sr)
        e = min(n, s + int(0.25 * sr))
        tt = np.arange(e - s) / sr
        out[s:e] += 0.55 * np.sin(2 * np.pi * (55 + 90 * np.exp(-tt * 30)) * tt) * np.exp(-tt * 12)
        hs = int((k + 0.5) * beat * sr)
        he = min(n, hs + int(0.05 * sr))
        if hs < n:
            out[hs:he] += 0.06 * np.random.default_rng(k).standard_normal(he - hs) * np.exp(-np.arange(he - hs) / sr * 80)
    # A-minor / F / C / G arpeggio, sixteenth notes.
    chords = [[57, 60, 64, 69], [53, 57, 60, 65], [48, 52, 55, 60], [55, 59, 62, 67]]
    step = beat / 4
    for i in range(int(seconds / step)):
        chord = chords[(i // 16) % 4]
        midi = chord[i % 4] + 12
        f = 440 * 2 ** ((midi - 69) / 12)
        s = int(i * step * sr)
        e = min(n, s + int(step * 0.9 * sr))
        tt = np.arange(e - s) / sr
        wave_ = np.sign(np.sin(2 * np.pi * f * tt)) * 0.5 + np.sin(2 * np.pi * f * tt) * 0.5
        out[s:e] += 0.07 * wave_ * np.exp(-tt * 9)
        if i % 4 == 0:  # bass on each beat
            fb = 440 * 2 ** ((chord[0] - 12 - 69) / 12)
            e2 = min(n, s + int(beat * 0.9 * sr))
            tb = np.arange(e2 - s) / sr
            out[s:e2] += 0.18 * np.sin(2 * np.pi * fb * tb) * np.exp(-tb * 3)
    fade = np.minimum(1, np.minimum(t / 0.8, (seconds - t) / 1.5))
    out = np.tanh(out * 1.4) * fade * 0.8
    data = (out * 32767).astype(np.int16)
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(data.tobytes())


def run(*args: str) -> None:
    subprocess.run(["ffmpeg", "-v", "error", "-y", *args], check=True)


FIT = f"scale={W}:-2,crop={W}:{H}:0:(ih-{H})/2,setsar=1,fps={FPS}"


def still_clip(png: pathlib.Path, overlay: pathlib.Path | None, seconds: float, out: pathlib.Path, zoom: bool = True) -> None:
    frames = int(seconds * FPS)
    z = f"zoompan=z='1+0.04*on/{frames}':x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':d={frames}:s={W}x{H}:fps={FPS}" if zoom else f"scale={W}:{H}"
    base = f"[0:v]scale={W}:-2,crop={W}:{H}:0:(ih-{H})/2,setsar=1,{z},format=yuv420p[b]"
    if overlay:
        run("-loop", "1", "-t", str(seconds), "-i", str(png), "-loop", "1", "-t", str(seconds), "-i", str(overlay),
            "-filter_complex", base + ";[1:v]format=rgba[o];[b][o]overlay=0:0:format=auto,format=yuv420p,fps=30",
            "-t", str(seconds), "-c:v", "libx264", "-pix_fmt", "yuv420p", "-r", str(FPS), str(out))
    else:
        run("-loop", "1", "-t", str(seconds), "-i", str(png), "-filter_complex", base,
            "-map", "[b]", "-t", str(seconds), "-c:v", "libx264", "-pix_fmt", "yuv420p", "-r", str(FPS), str(out))


def main() -> None:
    src, out = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
    shots = src / "shots"
    tmp = pathlib.Path(tempfile.mkdtemp(prefix="promo_"))
    parts = []

    # Intro: splash screen.
    still_clip(shots / f"{INTRO[0]}.png", None, INTRO[1], tmp / "p0.mp4", zoom=True)
    parts.append(tmp / "p0.mp4")

    # Gameplay with timed captions.
    inputs = ["-ss", "0", "-t", str(GAMEPLAY_SECONDS), "-i", str(src / "gameplay.mp4")]
    chain = f"[0:v]{FIT}[v0]"
    last = "v0"
    for i, (title, sub, a, b) in enumerate(GAME_CAPTIONS):
        png = tmp / f"g{i}.png"
        caption_png(png, title, sub)
        inputs += ["-loop", "1", "-t", str(GAMEPLAY_SECONDS), "-i", str(png)]
        chain += f";[{i + 1}:v]format=rgba,fade=t=in:st={a}:d=0.25:alpha=1,fade=t=out:st={b - 0.25}:d=0.25:alpha=1[c{i}]"
        chain += f";[{last}][c{i}]overlay=0:0:enable='between(t,{a},{b})'[v{i + 1}]"
        last = f"v{i + 1}"
    run(*inputs, "-filter_complex", chain, "-map", f"[{last}]", "-t", str(GAMEPLAY_SECONDS),
        "-c:v", "libx264", "-pix_fmt", "yuv420p", "-r", str(FPS), str(tmp / "p1.mp4"))
    parts.append(tmp / "p1.mp4")

    # Feature stills.
    for i, (name, title, sub, secs) in enumerate(STILLS):
        png = tmp / f"s{i}.png"
        caption_png(png, title, sub)
        clip = tmp / f"p{i + 2}.mp4"
        still_clip(shots / f"{name}.png", png, secs, clip)
        parts.append(clip)

    # Outro.
    png = tmp / "outro.png"
    caption_png(png, OUTRO[1], OUTRO[2], centered=True)
    clip = tmp / "pz.mp4"
    still_clip(shots / f"{OUTRO[0]}.png", png, OUTRO[3], clip)
    parts.append(clip)

    listing = tmp / "list.txt"
    listing.write_text("".join(f"file '{p.as_posix()}'\n" for p in parts), encoding="utf-8")
    run("-f", "concat", "-safe", "0", "-i", str(listing), "-c", "copy", str(tmp / "video.mp4"))

    total = INTRO[1] + GAMEPLAY_SECONDS + sum(s[3] for s in STILLS) + OUTRO[3]
    soundtrack(tmp / "music.wav", total)
    run("-i", str(tmp / "video.mp4"), "-i", str(tmp / "music.wav"), "-map", "0:v", "-map", "1:a",
        "-c:v", "libx264", "-profile:v", "high", "-level", "4.0", "-pix_fmt", "yuv420p", "-r", str(FPS),
        "-b:v", "10M", "-maxrate", "12M", "-bufsize", "20M",
        "-c:a", "aac", "-b:a", "256k", "-ar", "44100", "-shortest", "-movflags", "+faststart", str(out))
    print(f"wrote {out} ({total:.1f} s)")


if __name__ == "__main__":
    main()
