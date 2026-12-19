"""Makes art style concept pictures for Stick Crime 6 (for choosing a look, not game assets).

  python tools/gen_concepts.py            # every concept that is missing
  python tools/gen_concepts.py --only a   # just one

Each picture is tried ONCE (no retry, no surprise bills). Every call is logged with its token
counts in design/image_log.txt. The key is read at run time from outside the project (keys.py).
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
OUT = ROOT / "design" / "concepts"
LOG = ROOT / "design" / "image_log.txt"
MODEL = "gpt-image-2.6-flare"

# The same scene in every picture, so only the art style changes.
SCENE = (
    "Scene: a sunny tropical island town in a made-up chain of Florida-style keys. In the foreground two stick-figure "
    "characters stand next to a parked pink convertible car on a road: a man with a backwards black cap, a blue striped "
    "t-shirt and tan shorts holding a bamboo staff, and a woman with a dark ponytail, gold hoop earrings and a red top. "
    "They are stick figures: big round ball heads, simple dot eyes and a small mouth, thin tube arms and legs, "
    "mitten hands, clothes worn over the stick body. Behind them: a small red and white roadside convenience store "
    "with gas pumps, tall palm trees, a goofy stick-figure deputy in a tan uniform and hat by a black police cruiser, "
    "a small alligator on the grass, and in the distance a long low bridge over bright turquoise sea leading to "
    "another island. Third-person video game screenshot framing, camera a little behind and above the two characters. "
    "Original characters and world. No text, no letters, no numbers, no logos, no user interface."
)

CONCEPTS = {
    "a_pastel_flat_lowpoly": (
        "Art style: chunky low-poly 3D video game look from the early 2000s console era, clean and stable (no texture "
        "warping, no jitter). Flat-shaded faceted polygons with solid vertex colours and no detailed textures, "
        "a bold pastel palette of hot pink, teal, peach and lilac, a soft gradient sunset sky, long simple shadows, "
        "friendly and goofy, toy-like proportions. Not realistic."
    ),
    "b_ink_outline_toon": (
        "Art style: cel-shaded cartoon 3D video game look from the early 2000s console era. Thick black ink outlines "
        "around every character, car and building, two-tone toon shading with hard shadow edges, very saturated "
        "primary colours, bright midday sun, puffy cartoon clouds, exaggerated goofy expressions, comic-book energy. "
        "Simple low-poly shapes, smooth and clean. Not realistic."
    ),
    "c_chunky_painted_64": (
        "Art style: late 1990s 64-bit console 3D platformer look. Simple low-poly models covered in small hand-painted "
        "low-resolution textures with visible chunky pixels (painted wood planks, stucco, grass, sand), smooth "
        "gouraud shading, warm cheerful colours, a painted sky backdrop with soft clouds, slight distance haze, "
        "charming and goofy. Clean and stable picture, no warping. Not realistic."
    ),
    "d_breezy_cel_shaded": (
        "Art style: soft cel-shaded 3D adventure game look from the early 2000s console era. Smooth simple low-poly "
        "shapes filled with flat bright colours and one clean band of shadow, thin dark outlines, big expressive "
        "cartoon eyes and eyebrows on the round heads, a painterly blue sky with stylised swirly white clouds and "
        "curled wind lines, a sparkling stylised turquoise sea with simple white wave shapes, lush rounded palm "
        "fronds, breezy sunny storybook mood, charming and goofy. Original design. Not realistic."
    ),
}


def _log(line):
    with LOG.open("a", encoding="utf-8") as f:
        f.write(time.strftime("%Y-%m-%d %H:%M:%S ") + line + "\n")


def make_one(name, style, quality, key):
    out = OUT / f"{name}.png"
    if out.exists():
        return f"skip  {name}"
    body = json.dumps({"model": MODEL, "prompt": style + " " + SCENE, "size": "1536x1024",
                       "quality": quality, "n": 1}).encode()
    req = urllib.request.Request(
        "https://api.openai.com/v1/images/generations", data=body,
        headers={"Authorization": "Bearer " + key, "Content-Type": "application/json"})
    t0 = time.time()
    try:
        with urllib.request.urlopen(req, timeout=400) as resp:
            data = json.load(resp)
    except urllib.error.HTTPError as e:
        try:
            err = json.loads(e.read().decode()).get("error", {})
            detail = f"{err.get('code')} {str(err.get('message'))[:160]}"
        except Exception:
            detail = "?"
        line = f"FAIL  {name}  HTTP {e.code} {detail}"
        _log(line)
        return line
    except Exception as e:
        line = f"FAIL  {name}  {type(e).__name__}"
        _log(line)
        return line
    img = Image.open(io.BytesIO(base64.b64decode(data["data"][0]["b64_json"]))).convert("RGB")
    OUT.mkdir(parents=True, exist_ok=True)
    img.save(out, "PNG")                                   # re-saved, so no extra metadata rides along
    img.save(OUT / f"{name}.jpg", "JPEG", quality=90)      # smaller copy for sharing
    u = data.get("usage", {})
    line = (f"ok    {name}  {MODEL} {quality}  {img.size[0]}x{img.size[1]}  {time.time() - t0:.0f}s  "
            f"in={u.get('input_tokens')} out={u.get('output_tokens')}")
    _log(line)
    return line


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", nargs="*", help="first letters of the concepts to make, e.g. a c")
    ap.add_argument("--quality", default="high")
    args = ap.parse_args()
    todo = {k: v for k, v in CONCEPTS.items() if not args.only or k[0] in args.only}
    key = get_key("openai")
    with ThreadPoolExecutor(max_workers=3) as pool:
        for line in pool.map(lambda kv: make_one(kv[0], kv[1], args.quality, key), todo.items()):
            print(line)


if __name__ == "__main__":
    main()
