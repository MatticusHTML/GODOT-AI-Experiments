"""Builds design/CHARACTERS.html (the pick-8 sheet) from data/characters.json. Run: python tools/make_sheet.py"""
import html, json, re, pathlib
root = pathlib.Path(__file__).resolve().parent.parent
chars = json.loads((root / "data/characters.json").read_text(encoding="utf-8"))
clean = lambda s: re.sub(r"\[[^\]]*\]\s*", "", s).strip()
e = html.escape
cards = []
for i, c in enumerate(chars, 1):
    lines = "".join(
        f'<div class="line"><button class="play" data-src="../assets/voices/{c["id"]}_{n}.ogg" title="Play">&#9654;</button>'
        f'<span>&ldquo;{e(clean(t))}&rdquo;</span></div>' for n, t in enumerate(c["lines"], 1))
    s = c["ship"]
    cards.append(f'''
<article class="card" id="{c["id"]}" style="--c:{c["color"]}">
  <label class="pick"><input type="checkbox" data-id="{c["id"]}" data-name="{e(c["name"])}" data-call="{e(c["callsign"])}"><span>Pick</span></label>
  <div class="top">
    <img class="portrait" src="../assets/portraits/{c["id"]}.webp" alt="{e(c["name"])}">
    <div>
      <div class="num">#{i:02d}</div>
      <h2>{e(c["name"])}</h2>
      <div class="call">&ldquo;{e(c["callsign"])}&rdquo; &middot; {e(c["species"])} &middot; {e(c["role"])}</div>
      <div class="type">{e(c["type"])}</div>
    </div>
  </div>
  <p><b>Personality.</b> {e(c["personality"])}</p>
  <p><b>Background.</b> {e(c["background"])}</p>
  <div class="lines">{lines}</div>
  <div class="ship">
    <img src="../assets/ships/{c["id"]}.webp" alt="{e(s["name"])}">
    <div><h3>{e(s["name"])} <small>{e(s["class"])}</small></h3><p>{e(s["description"])}</p></div>
  </div>
</article>''')
page = f'''<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><title>Grid Defenders: pick your 8 pilots</title>
<meta name="viewport" content="width=device-width, initial-scale=1">
<style>
:root {{ color-scheme: dark; }}
* {{ box-sizing: border-box; }}
body {{ margin: 0; font: 15px/1.5 "Segoe UI", Bahnschrift, system-ui, sans-serif; background: #070a14; color: #dfe7f5; }}
header {{ position: sticky; top: 0; z-index: 5; display: flex; gap: 16px; align-items: center; flex-wrap: wrap;
  padding: 14px 28px; background: rgba(7,10,20,.94); border-bottom: 1px solid #1d2742; backdrop-filter: blur(6px); }}
h1 {{ margin: 0; font: 600 24px Bahnschrift, "Segoe UI", sans-serif; letter-spacing: .04em; }}
#count {{ font: 600 18px Bahnschrift, sans-serif; color: #ffd75e; }}
#count.full {{ color: #6dffa0; }}
header button, header label {{ background: #121a30; color: #dfe7f5; border: 1px solid #2c3a63; border-radius: 6px; padding: 6px 12px; cursor: pointer; font: inherit; }}
header button:hover {{ border-color: #6fd3ff; }}
.hint {{ color: #8b9bbd; font-size: 13px; }}
main {{ display: grid; grid-template-columns: repeat(auto-fill, minmax(520px, 1fr)); gap: 18px; padding: 22px 28px 60px; }}
.card {{ position: relative; background: #0d1324; border: 1px solid #1d2742; border-left: 4px solid var(--c); border-radius: 10px; padding: 18px; }}
.card.picked {{ border-color: var(--c); box-shadow: 0 0 0 1px var(--c), 0 0 24px color-mix(in srgb, var(--c) 30%, transparent); }}
.top {{ display: flex; gap: 16px; align-items: center; }}
.portrait {{ width: 128px; height: 128px; border-radius: 8px; border: 2px solid var(--c); object-fit: cover; flex: none; }}
.num {{ color: #6b7a9c; font-size: 12px; }}
h2 {{ margin: 0; font: 600 21px Bahnschrift, "Segoe UI", sans-serif; }}
.call {{ color: var(--c); font-weight: 600; }}
.type {{ display: inline-block; margin-top: 6px; padding: 2px 10px; border-radius: 99px; background: color-mix(in srgb, var(--c) 18%, #0d1324); font-size: 13px; }}
p {{ margin: 10px 0 0; color: #c6d0e4; }}
.lines {{ margin-top: 12px; display: grid; gap: 6px; }}
.line {{ display: flex; gap: 10px; align-items: flex-start; background: #0a0f1d; border-radius: 6px; padding: 8px 10px; }}
.play {{ flex: none; width: 30px; height: 30px; border-radius: 50%; border: 1px solid var(--c); background: transparent; color: var(--c); cursor: pointer; }}
.play.on {{ background: var(--c); color: #0a0f1d; }}
.ship {{ display: flex; gap: 14px; margin-top: 14px; align-items: center; }}
.ship img {{ width: 210px; border-radius: 6px; flex: none; }}
.ship h3 {{ margin: 0; font: 600 17px Bahnschrift, sans-serif; }}
.ship small {{ color: #8b9bbd; font-weight: 400; }}
.ship p {{ margin-top: 4px; font-size: 14px; }}
.pick {{ position: absolute; top: 14px; right: 14px; display: flex; gap: 6px; align-items: center; cursor: pointer;
  background: #121a30; border: 1px solid #2c3a63; border-radius: 6px; padding: 4px 10px; font-weight: 600; }}
.pick input {{ width: 18px; height: 18px; accent-color: var(--c); }}
body.only-picked .card:not(.picked) {{ display: none; }}
@media print {{ header {{ position: static; }} .play {{ display: none; }} }}
</style></head><body>
<header>
  <h1>GRID DEFENDERS &middot; PILOT SELECTOR</h1>
  <span id="count">Picked 0 / 8</span>
  <button id="copy">Copy my picks</button>
  <label><input type="checkbox" id="only"> Show only my picks</label>
  <button id="clear">Clear</button>
  <span class="hint">Tick 8 pilots. Your ticks are remembered in this browser. Play buttons use the real voice clips.</span>
</header>
<main>{"".join(cards)}
</main>
<script>
const KEY = "grid-defenders-picks";
const boxes = [...document.querySelectorAll(".pick input")];
const saved = new Set(JSON.parse(localStorage.getItem(KEY) || "[]"));
const count = document.getElementById("count");
function refresh() {{
  const picked = boxes.filter(b => b.checked);
  boxes.forEach(b => b.closest(".card").classList.toggle("picked", b.checked));
  count.textContent = `Picked ${{picked.length}} / 8` + (picked.length > 8 ? " (that's more than 8!)" : "");
  count.classList.toggle("full", picked.length === 8);
  localStorage.setItem(KEY, JSON.stringify(picked.map(b => b.dataset.id)));
}}
boxes.forEach(b => {{ b.checked = saved.has(b.dataset.id); b.addEventListener("change", refresh); }});
refresh();
document.getElementById("only").addEventListener("change", e => document.body.classList.toggle("only-picked", e.target.checked));
document.getElementById("clear").addEventListener("click", () => {{ boxes.forEach(b => b.checked = false); refresh(); }});
document.getElementById("copy").addEventListener("click", async () => {{
  const txt = "My 8 Grid Defenders pilots:\\n" + boxes.filter(b => b.checked).map((b, i) => `${{i + 1}}. ${{b.dataset.name}} "${{b.dataset.call}}"`).join("\\n");
  try {{ await navigator.clipboard.writeText(txt); alert("Copied! Paste it in the chat."); }} catch {{ prompt("Copy this:", txt); }}
}});
const audio = new Audio();
let on = null;
document.querySelectorAll(".play").forEach(btn => btn.addEventListener("click", () => {{
  if (on) on.classList.remove("on");
  if (on === btn && !audio.paused) {{ audio.pause(); on = null; return; }}
  audio.src = btn.dataset.src; audio.play(); on = btn; btn.classList.add("on");
}}));
audio.addEventListener("ended", () => {{ if (on) on.classList.remove("on"); on = null; }});
</script>
</body></html>'''
(root / "design/CHARACTERS.html").write_text(page, encoding="utf-8")
print("wrote design/CHARACTERS.html with", len(chars), "pilots")
