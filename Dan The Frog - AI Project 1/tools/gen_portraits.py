"""Generates one driver portrait per car in assets/data/cars.json.

  python tools/gen_portraits.py --only kaminari   # just one (good for a test)
  python tools/gen_portraits.py                   # every portrait that is missing

Images are requested at 1024x1024, shrunk to 512x512 WebP in memory and saved to
assets/portraits/. The big originals are never written into the project.
Portraits that already exist are skipped, so re-running costs nothing.
Each image is tried ONCE. There is no automatic retry, to avoid surprise bills.
"""
import argparse
import base64
import io
import json
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from PIL import Image

from keys import get_key

ROOT = Path(__file__).resolve().parents[1]
OUT_DIR = ROOT / "assets" / "portraits"
PROMPTS = json.loads((ROOT / "tools" / "portrait_prompts.json").read_text(encoding="utf-8"))
STYLE = (
    "Character portrait for a retro 1990s arcade racing game driver select screen. "
    "Head and shoulders, centered, facing the viewer. Painted synthwave illustration, "
    "strong magenta and cyan neon rim lighting, dark night background with soft neon bokeh, "
    "subtle film grain. No text, no letters, no logos, no border. Fictional character: "
)


def make_one(car: dict, model: str, quality: str, key: str) -> str:
    out = OUT_DIR / f"{car['id']}.webp"
    if out.exists():
        return f"skip  {car['id']} (already exists)"
    body = json.dumps({
        "model": model,
        "prompt": STYLE + PROMPTS[car["id"]],
        "size": "1024x1024",
        "quality": quality,
        "n": 1,
    }).encode()
    req = urllib.request.Request(
        "https://api.openai.com/v1/images/generations",
        data=body,
        headers={"Authorization": "Bearer " + key, "Content-Type": "application/json"},
    )
    try:
        with urllib.request.urlopen(req, timeout=240) as resp:
            data = json.load(resp)
    except urllib.error.HTTPError as e:
        # Only print the status and error code. Full messages can echo part of a key.
        code = json.loads(e.read().decode()).get("error", {}).get("code")
        return f"FAIL  {car['id']}  HTTP {e.code} {code}"
    except Exception as e:  # timeouts, no network
        return f"FAIL  {car['id']}  {type(e).__name__}"

    img = Image.open(io.BytesIO(base64.b64decode(data["data"][0]["b64_json"])))
    img.convert("RGB").resize((512, 512), Image.LANCZOS).save(out, "WEBP", quality=82, method=6)
    usage = data.get("usage", {})
    return f"ok    {car['id']}  {out.stat().st_size // 1024} KB  output_tokens={usage.get('output_tokens')}"


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", nargs="*", help="car ids to generate (default: all missing)")
    ap.add_argument("--model", default="gpt-image-2.6-sunburst")
    ap.add_argument("--quality", default="medium", choices=["low", "medium", "high"])
    args = ap.parse_args()

    cars = json.loads((ROOT / "assets" / "data" / "cars.json").read_text(encoding="utf-8"))
    if args.only:
        cars = [c for c in cars if c["id"] in args.only]
    key = get_key("openai")
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    with ThreadPoolExecutor(max_workers=4) as pool:
        for line in pool.map(lambda c: make_one(c, args.model, args.quality, key), cars):
            print(line, flush=True)


if __name__ == "__main__":
    main()
