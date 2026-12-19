"""Makes the character portraits, ship art and menu backgrounds.

  python tools/gen_images.py --only portrait:juno ship:juno   # a few
  python tools/gen_images.py                                 # everything missing

Portraits: 1024x1024 asked, saved as 512x512 WebP in assets/portraits/.
Ships:     1536x1024 asked, saved as 768x512 WebP in assets/ships/.
Menus:     1536x1024 asked, cropped to 16:9 and saved as 1536x864 WebP in assets/menus/.
Files that already exist are skipped. Each image is tried ONCE (no retry, no surprise bills).
Every call is appended to design/image_log.txt so the cost can be counted.
The key is read at run time from outside the project (see keys.py) and never written anywhere.
"""
import argparse
import base64
import io
import json
import time
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from PIL import Image

from keys import get_key

ROOT = Path(__file__).resolve().parents[1]
CHARS = json.loads((ROOT / "data" / "characters.json").read_text(encoding="utf-8"))
LOG = ROOT / "design" / "image_log.txt"

PORTRAIT_STYLE = (
    "Character portrait for a 1990s-style space combat video game, shown in a cockpit comm screen. "
    "Head and shoulders, centered, facing the viewer, square framing. Painted illustration with bold clean "
    "shapes and expressive face, dramatic rim light in the character's accent color, dark navy background "
    "with faint glowing grid lines. No text, no letters, no logos, no border. Original fictional character: "
)
SHIP_STYLE = (
    "Original spacecraft concept art for a 1990s-style space combat video game hangar screen. "
    "Three-quarter front view of one ship in flight, centered, the whole ship visible with margin around it. "
    "Painted illustration, clean readable silhouette, dramatic lighting, dark starfield background with a faint "
    "blue planet glow at the bottom. No text, no letters, no numbers, no logos, no people. The ship: "
)
MENUS = {
    "menu_command": "Wide cinematic view of planet Earth from high orbit at night, city lights glowing, wrapped in a "
    "delicate glowing cyan hexagonal energy net linking hundreds of small defense satellites. Calm, clean, hopeful. "
    "The planet sits on the right third, the left side is quiet dark space. Painted sci-fi key art, no text, no logos.",
    "menu_arcade": "Explosive 1990s arcade box-art style space battle: four small original starfighters of different "
    "colors streak from left to right past a colossal black and crimson alien mothership, bright laser fire, "
    "big orange explosions, Earth's blue horizon below. Bold saturated colors, dynamic diagonal composition. "
    "Painted illustration, no text, no logos, no letters.",
    "menu_hangar": "Inside a dim military hangar bay of an orbital space station, one sleek original starfighter "
    "sits on a launch rail under warm work lights, mechanics' tools and cables around it, a huge open bay door "
    "shows the blue Earth outside. Cozy, quiet, before-the-mission mood. Painted sci-fi illustration, no text, no logos, no people.",
    "menu_deep": "Vast quiet deep space, a soft violet and teal nebula drifting across sparse stars, a thin glowing "
    "crescent of Earth at the very bottom right edge, lots of empty dark space, very calm and minimal, dreamy and chill. "
    "Painted illustration, no text, no logos, no ships.",
}


def jobs():
    out = []
    for c in CHARS:
        out.append(("portrait:" + c["id"], PORTRAIT_STYLE + c["portrait"] + ". Accent color " + c["color"] + ".",
                    "1024x1024", ROOT / "assets" / "portraits" / f"{c['id']}.webp", (512, 512)))
        out.append(("ship:" + c["id"], SHIP_STYLE + c["ship"]["prompt"] + ".",
                    "1536x1024", ROOT / "assets" / "ships" / f"{c['id']}.webp", (768, 512)))
    for mid, prompt in MENUS.items():
        out.append(("menu:" + mid, prompt, "1536x1024", ROOT / "assets" / "menus" / f"{mid}.webp", "169"))
    return out


def make_one(job, model, quality, key):
    name, prompt, size, out, target = job
    if out.exists():
        return f"skip  {name}"
    body = json.dumps({"model": model, "prompt": prompt, "size": size, "quality": quality, "n": 1}).encode()
    req = urllib.request.Request(
        "https://api.openai.com/v1/images/generations", data=body,
        headers={"Authorization": "Bearer " + key, "Content-Type": "application/json"})
    t0 = time.time()
    try:
        with urllib.request.urlopen(req, timeout=300) as resp:
            data = json.load(resp)
    except urllib.error.HTTPError as e:
        try:
            code = json.loads(e.read().decode()).get("error", {}).get("code")
        except Exception:
            code = "?"
        line = f"FAIL  {name}  HTTP {e.code} {code}"
        _log(line)
        return line
    except Exception as e:
        line = f"FAIL  {name}  {type(e).__name__}"
        _log(line)
        return line
    img = Image.open(io.BytesIO(base64.b64decode(data["data"][0]["b64_json"]))).convert("RGB")
    if target == "169":
        w, h = img.size
        nh = int(w * 9 / 16)
        top = (h - nh) // 2
        img = img.crop((0, top, w, top + nh))
    else:
        img = img.resize(target, Image.LANCZOS)
    out.parent.mkdir(parents=True, exist_ok=True)
    img.save(out, "WEBP", quality=85, method=6)  # Pillow writes no text metadata into WebP
    u = data.get("usage", {})
    line = (f"ok    {name}  {out.stat().st_size // 1024} KB  {time.time() - t0:.0f}s  "
            f"in={u.get('input_tokens')} out={u.get('output_tokens')}")
    _log(line)
    return line


def _log(line):
    with LOG.open("a", encoding="utf-8") as f:
        f.write(time.strftime("%Y-%m-%d %H:%M:%S ") + line + "\n")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", nargs="*")
    ap.add_argument("--model", default="gpt-image-2.6-sunburst")
    ap.add_argument("--quality", default="medium", choices=["low", "medium", "high"])
    ap.add_argument("--workers", type=int, default=4)
    args = ap.parse_args()
    todo = jobs()
    if args.only:
        todo = [j for j in todo if j[0] in args.only]
    key = get_key("openai")
    with ThreadPoolExecutor(max_workers=args.workers) as pool:
        for line in pool.map(lambda j: make_one(j, args.model, args.quality, key), todo):
            print(line, flush=True)


if __name__ == "__main__":
    main()
