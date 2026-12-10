"""Builds the public GitHub Pages site (privacy policy, support) into ./_site.

The privacy policy page is generated from docs/PRIVACY-POLICY.md so the two
never drift apart. Standard library only.

Usage: python tools/build_site.py [output_dir]
"""
import html
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "_site"
CONTACT = "nuriikahramann@gmail.com"

CSS = """
:root{color-scheme:dark;--ink:#F2F6FF;--mute:#9DB2DC;--gold:#FFD23F;--cyan:#38E1FF}
*{box-sizing:border-box}
body{margin:0;font:17px/1.6 system-ui,-apple-system,"Segoe UI",Roboto,sans-serif;color:var(--ink);
  background:radial-gradient(circle at 50% 0,#1A3A8A,#070C22 60%) fixed}
main{max-width:720px;margin:0 auto;padding:32px 20px 64px}
h1{font-size:34px;line-height:1.15;margin:8px 0 4px;letter-spacing:.02em}
h1 span{color:var(--gold)}
h2{font-size:22px;margin:32px 0 8px;color:var(--cyan)}
p,li{color:#DCE6FF}
em{color:var(--mute)}
a{color:var(--cyan)}
nav{display:flex;gap:16px;flex-wrap:wrap;font-weight:600}
nav a{text-decoration:none;padding:10px 0}
.card{border:1px solid #2C4583;border-radius:16px;background:#ffffff0a;padding:18px 20px;margin-top:20px}
footer{margin-top:48px;color:var(--mute);font-size:14px}
"""


def page(title: str, body: str, lang: str = "tr") -> str:
    return f"""<!DOCTYPE html>
<html lang="{lang}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>{html.escape(title)}</title>
<style>{CSS}</style>
</head>
<body>
<main>
<nav><a href="/BallLock/">BALL LOCK</a><a href="/BallLock/privacy/">Gizlilik</a><a href="/BallLock/support/">Destek</a></nav>
{body}
<footer>© 2026 Nuri Kahraman · <a href="mailto:{CONTACT}">{CONTACT}</a></footer>
</main>
</body>
</html>
"""


def inline(text: str) -> str:
    text = html.escape(text, quote=False)
    text = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", text)
    text = re.sub(r"(?<!\w)_(.+?)_(?!\w)", r"<em>\1</em>", text)
    text = re.sub(r"(https://[^\s<)]+)", r'<a href="\1">\1</a>', text)
    text = re.sub(r"([\w.+-]+@[\w-]+\.[\w.]+\w)", r'<a href="mailto:\1">\1</a>', text)
    return text


def markdown(md: str) -> str:
    """Tiny converter for the subset the policy uses: headings, bullets, paragraphs."""
    out, items = [], []

    def flush():
        if items:
            out.append("<ul>" + "".join(f"<li>{inline(i)}</li>" for i in items) + "</ul>")
            items.clear()

    for line in md.splitlines():
        if line.startswith("- "):
            items.append(line[2:])
            continue
        flush()
        if line.startswith("## "):
            out.append(f"<h2>{inline(line[3:])}</h2>")
        elif line.startswith("# "):
            out.append(f"<h1>{inline(line[2:])}</h1>")
        elif line.strip():
            out.append(f"<p>{inline(line)}</p>")
    flush()
    return "\n".join(out)


def main() -> None:
    policy = (ROOT / "docs" / "PRIVACY-POLICY.md").read_text(encoding="utf-8")
    policy_en = (ROOT / "docs" / "PRIVACY-POLICY.en.md").read_text(encoding="utf-8")
    pages = {
        "index.html": page("BALL LOCK", f"""
<h1>BALL <span>LOCK</span></h1>
<p>Tek dokunuşla kasayı aç. İbre topun üzerine geldiği an dokun, topları patlat, kilidi aç.</p>
<div class="card"><p>Oyun yakında App Store'da.</p>
<p><a href="privacy/">Gizlilik Politikası</a> · <a href="support/">Destek</a></p></div>
"""),
        "privacy/index.html": page("BALL LOCK — Gizlilik Politikası",
                                   '<p><a href="en/">English</a></p>' + markdown(policy)),
        "privacy/en/index.html": page("BALL LOCK — Privacy Policy",
                                      '<p><a href="../">Türkçe</a></p>' + markdown(policy_en), lang="en"),
        "support/index.html": page("BALL LOCK — Destek", f"""
<h1>Destek</h1>
<p>Soru, hata bildirimi ya da öneri için e-posta gönder: <a href="mailto:{CONTACT}">{CONTACT}</a></p>
<p lang="en"><em>Support in English: email <a href="mailto:{CONTACT}">{CONTACT}</a>. Privacy policy: <a href="../privacy/en/">English</a>.</em></p>
<h2>Sık sorulanlar</h2>
<ul>
<li><strong>"Reklamsız" satın alımım görünmüyor.</strong> Ayarlar → "SATIN ALIMLARI GERİ YÜKLE" düğmesine dokun. Aynı Apple kimliğiyle giriş yapmış olmalısın.</li>
<li><strong>İlerlemem kayboldu.</strong> İlerleme yalnızca cihazında saklanır; oyunu silersen ilerleme de silinir.</li>
<li><strong>Lider tablosunda görünmüyorum.</strong> Game Center'a giriş yapmış olman gerekir (iPhone Ayarlar → Game Center).</li>
<li><strong>Reklam izni ve kişiselleştirme.</strong> Ayarlar → "GİZLİLİK SEÇENEKLERİ". Ayrıntılar <a href="../privacy/">Gizlilik Politikası</a>'nda.</li>
</ul>
"""),
    }
    for rel, text in pages.items():
        path = OUT / rel
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8", newline="\n")
    (OUT / ".nojekyll").write_text("", encoding="utf-8")
    print(f"site built: {OUT}")


if __name__ == "__main__":
    main()
