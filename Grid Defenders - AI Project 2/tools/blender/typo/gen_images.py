"""Pictures for Typo's ship (OpenAI images, one try each, done files are skipped). gen_images.py <game tools folder>
The key is read at run time by the game's tools/keys.py."""
import base64, json, sys, urllib.request, urllib.error, datetime
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
sys.dont_write_bytecode = True
sys.path.insert(0, sys.argv[1])
from keys import get_key
OUT = Path(__file__).resolve().parents[1] / "ai_images"
P = {
 "typo_paint": ("opaque", "Seamless tileable game texture, flat straight-on view, evenly lit, no perspective: glossy black glass that somebody "
   "painted white by hand with a wide house-painting brush. Thick chalky warm-white paint covers about four fifths of the surface in broad "
   "overlapping brush strokes with visible bristle lines, and here and there are ragged missed patches and thin gaps where clean black glass "
   "shows through. Hand-painted 1990s space game style, bold clean shapes, strictly white and black, no grey haze, no dirt. "
   "Fills the whole frame edge to edge. No text, no letters, no logos."),
 "typo_dandelion": ("transparent", "A single cheerful dandelion painted by hand by a careful, slightly clumsy little robot: one big round bright "
   "yellow flower head with many short petals and an orange middle, a gently curved green stem, two jagged green dandelion leaves at the bottom. "
   "Naive folk-art brush strokes, thick opaque paint, bold clean shapes, simple and charming. Flat front view, whole flower visible, centered, "
   "fills the frame from top to bottom. Isolated on a fully transparent background, no shadow, no border, no text."),
}
key = get_key("openai")
def go(it):
    name, (bg, prompt) = it
    out = OUT / f"{name}.png"
    if out.exists(): return print("skip", name)
    body = json.dumps({"model": "gpt-image-2.6-sunburst", "prompt": prompt, "size": "1024x1024", "quality": "high", "n": 1, "background": bg, "output_format": "png"}).encode()
    req = urllib.request.Request("https://api.openai.com/v1/images/generations", data=body, headers={"Authorization": "Bearer " + key, "Content-Type": "application/json"})
    try: d = json.load(urllib.request.urlopen(req, timeout=300))
    except urllib.error.HTTPError as e: return print("FAILED", name, e.code, e.read()[:300])
    out.write_bytes(base64.b64decode(d["data"][0]["b64_json"]))
    line = f"{datetime.datetime.now().isoformat(timespec='seconds')} | {name} | sunburst high 1024 | {json.dumps(d.get('usage'))}"
    (OUT / "spend_log.txt").open("a").write(line + "\n"); print(line)
with ThreadPoolExecutor(2) as p: list(p.map(go, P.items()))
