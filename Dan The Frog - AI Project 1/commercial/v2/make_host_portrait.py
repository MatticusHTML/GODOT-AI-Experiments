"""Makes the portrait of THE HOST, the announcer of Commercial 2 (NOT a roster driver: he is never added to the game).

  python commercial/v2/make_host_portrait.py          (skips if the picture already exists; each image is tried ONCE)

Same look as the roster portraits (tools/gen_portraits.py): 1024 px request, shrunk to 512 px WebP, nothing else written.
The key is read at run time by tools/keys.py and never printed.
"""
import base64, io, json, sys, urllib.error, urllib.request
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from keys import get_key  # noqa: E402

OUT = ROOT.parent / "Commercial" / "v2" / "host" / "host.webp"
STYLE = (
    "Character portrait for a retro 1990s arcade racing game driver select screen. "
    "Head and shoulders, centered, facing the viewer. Painted synthwave illustration, "
    "strong magenta and cyan neon rim lighting, dark night background with soft neon bokeh, "
    "subtle film grain. No text, no letters, no logos, no border. Fictional character: "
)
HOST = ("a big, charismatic arena and game-show announcer in his mid 40s, huge beaming grin, slicked-back dark hair, "
        "a sparkling magenta sequin tuxedo jacket with a gold star pin, a headset microphone curving by his cheek, "
        "one eyebrow raised, pure showman energy")


def main() -> None:
    if OUT.exists():
        print("skip: already exists")
        return
    body = json.dumps({"model": "gpt-image-2.6-sunburst", "prompt": STYLE + HOST, "size": "1024x1024", "quality": "medium", "n": 1}).encode()
    req = urllib.request.Request("https://api.openai.com/v1/images/generations", data=body,
                                 headers={"Authorization": "Bearer " + get_key("openai"), "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=240) as resp:
            data = json.load(resp)
    except urllib.error.HTTPError as e:
        print("FAIL HTTP", e.code, json.loads(e.read().decode()).get("error", {}).get("code"))   # status and code only
        return
    img = Image.open(io.BytesIO(base64.b64decode(data["data"][0]["b64_json"])))
    OUT.parent.mkdir(parents=True, exist_ok=True)
    img.convert("RGB").resize((512, 512), Image.LANCZOS).save(OUT, "WEBP", quality=82, method=6)
    print("ok", OUT.stat().st_size // 1024, "KB; output_tokens =", data.get("usage", {}).get("output_tokens"))


if __name__ == "__main__":
    main()
