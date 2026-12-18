"""Builds 'Banter Preview.html' (the page and its pictures) plus one small companion script per clip in _page_clips\\, and 'Preview Banter.bat'.

  python build/make_page.py

The audio is embedded on purpose: browsers refuse to analyse audio loaded from separate files opened straight
from a folder, and the portrait frame pulsing with the voice needs that analysis. Headings use the game's own
pixel font, drawn to small images here, so the page needs no fonts and no internet.
"""
import base64
import io
import json
import shutil
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
GAME = ROOT.parent   # banter\ lives at the game project root
UNIT = 6  # one font "pixel" is 6 pixels in the game's font atlas


def load_font() -> dict:
    atlas = Image.open(GAME / "assets" / "fonts" / "retro.png").convert("RGBA")
    glyphs = {}
    for line in (GAME / "assets" / "fonts" / "retro.fnt").read_text().splitlines():
        if line.startswith("char "):
            f = dict(p.split("=") for p in line.split()[1:])
            x, y, w, h = int(f["x"]), int(f["y"]), int(f["width"]), int(f["height"])
            glyphs[chr(int(f["id"]))] = (atlas.crop((x, y, x + w, y + h)).getchannel("A"), int(f["xadvance"]), int(f["yoffset"]))
    return glyphs


GLYPHS = load_font()


def pixel_text(text: str, scale: int, color: str, glow: bool = False) -> str:
    """The text in the game's pixel font as a PNG data URL (crisp, any colour)."""
    text = text.upper()
    pieces, x = [], 0
    for ch in text:
        if ch == " " or ch not in GLYPHS:
            x += 5 * scale
            continue
        mask, adv, yoff = GLYPHS[ch]
        small = mask.resize((max(round(mask.width / UNIT), 1), max(round(mask.height / UNIT), 1)), Image.NEAREST)
        pieces.append((x, round(yoff / UNIT) * scale, small.resize((small.width * scale, small.height * scale), Image.NEAREST)))
        x += round(adv / UNIT) * scale + scale
    h = max((y + m.height for _, y, m in pieces), default=1) + scale
    canvas = Image.new("RGBA", (max(x, 1), h), (0, 0, 0, 0))
    rgb = tuple(int(color.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4))
    for px, py, m in pieces:
        canvas.paste(Image.new("RGBA", m.size, rgb + (255,)), (px, py), m)
    buf = io.BytesIO()
    canvas.save(buf, "PNG", optimize=True)
    return "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode()


def b64(path: Path) -> str:
    return base64.b64encode(path.read_bytes()).decode()


def main() -> None:
    data = json.loads((ROOT / "lines.json").read_text(encoding="utf-8"))
    cars = json.loads((GAME / "assets" / "data" / "cars.json").read_text(encoding="utf-8"))
    drivers = {c["id"]: c["driver"] for c in cars}
    drivers["final_boss"] = "Final Boss"

    (ROOT / "portraits").mkdir(exist_ok=True)
    images = {"title": pixel_text("BANTER PREVIEW", 3, "#ff2bd6")}
    for sid, c in data["cast"].items():
        mine = ROOT / "portraits" / f"{c['portrait']}.webp"
        if not mine.exists():                                   # the game's own portrait, copied once
            shutil.copy2(GAME / "assets" / "portraits" / f"{c['portrait']}.webp", mine)
        images["name_" + sid] = pixel_text(c["name"], 4, c["color"])
        images[c["portrait"]] = "data:image/webp;base64," + b64(mine)

    # one tiny companion script per clip: the page loads it only when that line is first played
    clips = ROOT / "_page_clips"
    clips.mkdir(exist_ok=True)
    lines, missing, wrote = [], [], 0
    for r in data["lines"]:
        f = ROOT / r["file"]
        if not f.exists():
            missing.append(r["id"])
            continue
        w = clips / f"{r['id']}.js"
        if not w.exists() or w.stat().st_mtime < f.stat().st_mtime:
            w.write_text('(window.__clips=window.__clips||{})["%s"]="%s";' % (r["id"], b64(f)), encoding="ascii")
            wrote += 1
        lines.append({"id": r["id"], "speaker": r["speaker"], "trigger": r["trigger"], "target": r["target"], "text": r["text"]})
    keep = {f"{l['id']}.js" for l in lines}
    stale = [w for w in clips.glob("*.js") if w.name not in keep]
    for w in stale:
        w.unlink()

    cast = {sid: {k: c[k] for k in ("name", "portrait", "color", "vibe")} for sid, c in data["cast"].items()}   # nothing about how voices are made
    payload = {"cast": cast, "order": list(data["cast"].keys()), "lines": lines, "images": images, "drivers": drivers}
    html = (HERE / "page_template.html").read_text(encoding="utf-8").replace(
        "__DATA__", json.dumps(payload, ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/"))
    out = ROOT / "Banter Preview.html"
    out.write_text(html, encoding="utf-8")
    (ROOT / "Preview Banter.bat").write_text(
        '@echo off\r\nrem Double-click to open the banter preview page in your normal browser. Nothing is installed or uploaded.\r\n'
        'if not exist "%~dp0Banter Preview.html" (\r\n  echo Could not find "Banter Preview.html" next to this file.\r\n  pause\r\n  exit /b 1\r\n)\r\n'
        'start "" "%~dp0Banter Preview.html"\r\n', encoding="utf-8", newline="")
    size = sum(w.stat().st_size for w in clips.glob("*.js")) / 1e6
    print(f"page: {len(lines)} lines listed ({out.stat().st_size / 1e6:.2f} MB html), {wrote} clip scripts written, {len(stale)} stale removed, "
          f"{len(missing)} lines without audio yet | _page_clips total {size:.1f} MB")
    if missing:
        print("no audio yet:", missing[:6], "..." if len(missing) > 6 else "")


if __name__ == "__main__":
    main()
