"""Two texture swatches for damaged ships (OpenAI images, one try each). Key is read by the game's tools/keys.py."""
import base64, json, sys, time, urllib.request, datetime
from pathlib import Path
sys.path.insert(0, sys.argv[1])
from keys import get_key
OUT = Path(__file__).resolve().parents[1] / "ai_images"
P = {
 "innards": "Seamless tileable game texture, flat straight-on view, evenly lit, no perspective: the torn-open inside of a small starfighter. "
   "Dense dark gunmetal machinery, thick bundled cables in muted red, yellow and teal, ribbed hoses, structural ribs, pipes, bolts, "
   "a few small burnt circuit boards. Hand-painted 1990s space game style with bold clean shapes, deep black gaps between parts. "
   "Fills the whole frame edge to edge. No text, no letters, no logos.",
 "burnt": "Seamless tileable game texture, flat straight-on view, evenly lit, no perspective: battle-damaged bare metal plating after an "
   "explosion. Scraped raw steel with gouges and long scratches, black soot blooms, heat-tinted bronze and blue patches, blistered edges, small pits. "
   "Hand-painted 1990s space game style, bold clean shapes, mid contrast. Fills the whole frame edge to edge. No text, no letters, no logos.",
}
key = get_key("openai")
for name, prompt in P.items():
    out = OUT / f"{name}.png"
    if out.exists():
        print("skip", name); continue
    body = json.dumps({"model": "gpt-image-2.6-sunburst", "prompt": prompt, "size": "1024x1024", "quality": "high", "n": 1}).encode()
    req = urllib.request.Request("https://api.openai.com/v1/images/generations", data=body,
        headers={"Authorization": "Bearer " + key, "Content-Type": "application/json"})
    try:
        d = json.load(urllib.request.urlopen(req, timeout=300))
    except urllib.error.HTTPError as e:
        print("FAILED", name, e.code, e.read()[:300]); continue
    out.write_bytes(base64.b64decode(d["data"][0]["b64_json"]))
    line = f"{datetime.datetime.now().isoformat(timespec='seconds')} | {name} | sunburst high 1024 | {json.dumps(d.get('usage'))}"
    (OUT / "spend_log.txt").open("a").write(line + "\n"); print(line)
