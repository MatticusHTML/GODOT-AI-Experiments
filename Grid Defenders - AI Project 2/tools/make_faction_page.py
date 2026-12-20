"""Builds design/alien_factions/index.html (the "Alien faction propositions" page) from factions.json.
Run with any Python 3 (on Arc-Box: Blender's, with -I). Every picture and sound is linked by a relative path.
"""
import html
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DIR = ROOT / "design" / "alien_factions"
data = json.loads((DIR / "factions.json").read_text(encoding="utf-8"))
env = json.loads((DIR / "environment_ideas.json").read_text(encoding="utf-8"))
E = html.escape


def faction(f):
    accent = f["colors"][2][1]
    sw = "".join(f'<span class="sw"><i style="background:{c}"></i>{E(n)} <code>{c}</code></span>' for n, c in f["colors"])
    theme = "".join(f"<li>{E(t)}</li>" for t in f["theme"])
    ships = ""
    for s in f["ships"]:
        k = s["key"]
        views = "".join(f'<a href="ships/{k}_{v}.jpg" target="_blank"><img src="ships/{k}_{v}.jpg" alt="{v}"></a>'
                        for v in ("front", "side", "top", "back"))
        ships += f"""
      <div class="ship">
        <a href="ships/{k}_hero.jpg" target="_blank"><img class="hero" src="ships/{k}_hero.jpg" alt="{E(s['name'])}"></a>
        <div class="views">{views}</div>
        <h4>{E(s['name'])} <span>{E(s['role'])}</span></h4>
        <p>{E(s['text'])}</p>
      </div>"""
    v = f["voice"]
    return f"""
  <section id="{f['key']}" style="--accent:{accent}">
    <div class="head">
      <h2>{E(f['name'])}</h2>
      <p class="tag">"{E(f['tagline'])}"</p>
    </div>
    <a href="concept/{f['key']}.jpg" target="_blank"><img class="concept" src="concept/{f['key']}.jpg" alt="concept art"></a>
    <div class="cols">
      <div>
        <h3>Who they are</h3><p>{E(f['pitch'])}</p>
        <h3>How they fight</h3><p>{E(f['fights_like'])}</p>
      </div>
      <div>
        <h3>Ship theme: what every ship of theirs shares</h3><ul>{theme}</ul>
        <div class="swatches">{sw}</div>
      </div>
    </div>
    <div class="voice">
      <button onclick="play('{f['key']}')">&#9654; Play voice line</button>
      <div><q>{E(v['line'])}</q><small>Voice: {E(v['name'])} (ElevenLabs library) + {E(v['effect'])}</small></div>
      <audio id="a_{f['key']}" src="voice/{f['key']}.ogg" preload="auto"></audio>
    </div>
    <h3>Sample ships (built in Blender, ready to drop in the game)</h3>
    <div class="ships">{ships}
    </div>
    <a href="ships/lineup_{f['key']}.jpg" target="_blank"><img class="lineup" src="ships/lineup_{f['key']}.jpg" alt="both ships"></a>
  </section>"""


def ideas():
    out = ""
    for g in env["groups"]:
        items = "".join(f"<li><b>{E(i['name'])}.</b> {E(i['text'])}</li>" for i in g["items"])
        out += f"<div class='idea'><h3>{E(g['title'])}</h3><ul>{items}</ul></div>"
    return out


nav = " ".join(f'<a href="#{f["key"]}" style="color:{f["colors"][2][1]}">{E(f["name"])}</a>' for f in data["factions"])
page = f"""<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><title>Grid Defenders - Alien faction propositions</title>
<meta name="viewport" content="width=device-width, initial-scale=1">
<style>
:root {{ color-scheme: dark; }}
body {{ margin:0; background:#07080d; color:#dfe4ee; font:16px/1.55 "Segoe UI", Bahnschrift, sans-serif; }}
header {{ padding:42px 6vw 18px; background:linear-gradient(#141a2e,#07080d); }}
header h1 {{ margin:0; font:800 42px Bahnschrift, "Segoe UI", sans-serif; letter-spacing:1px; }}
header p {{ max-width:900px; color:#aab3c5; }}
nav {{ position:sticky; top:0; z-index:5; background:#07080dee; padding:12px 6vw; border-bottom:1px solid #1d2335; }}
nav a {{ margin-right:22px; font-weight:700; text-decoration:none; }}
nav a.env {{ color:#9fd3ff; }}
section {{ padding:34px 6vw 46px; border-bottom:1px solid #1d2335; }}
.head h2 {{ margin:0; font:800 36px Bahnschrift, sans-serif; color:var(--accent); }}
.tag {{ margin:2px 0 16px; font-style:italic; color:#c8cfdd; }}
.concept {{ width:100%; border-radius:10px; box-shadow:0 0 0 1px #ffffff18, 0 10px 40px #000; }}
.cols {{ display:grid; grid-template-columns:1fr 1fr; gap:34px; margin-top:18px; }}
h3 {{ margin:18px 0 6px; font-size:14px; letter-spacing:1.5px; text-transform:uppercase; color:var(--accent, #9fd3ff); }}
ul {{ margin:0; padding-left:20px; }}
.swatches {{ margin-top:14px; display:flex; flex-wrap:wrap; gap:12px; font-size:13px; color:#aab3c5; }}
.sw i {{ display:inline-block; width:18px; height:18px; border-radius:4px; vertical-align:-4px; margin-right:6px;
  box-shadow:0 0 0 1px #ffffff30; }}
code {{ color:#6f7890; }}
.voice {{ display:flex; gap:18px; align-items:center; margin:22px 0 6px; padding:14px 18px; border-radius:10px;
  background:#0f1320; border-left:4px solid var(--accent); }}
.voice button {{ flex:none; padding:10px 16px; border:0; border-radius:8px; background:var(--accent); color:#000;
  font-weight:800; cursor:pointer; }}
.voice q {{ display:block; font-size:19px; color:#fff; }}
.voice small {{ color:#8892a8; }}
.ships {{ display:grid; grid-template-columns:1fr 1fr; gap:26px; }}
.ship {{ background:#0d1019; border-radius:10px; padding:12px; box-shadow:0 0 0 1px #ffffff12; }}
.ship .hero {{ width:100%; border-radius:6px; }}
.views {{ display:grid; grid-template-columns:repeat(4,1fr); gap:6px; margin-top:6px; }}
.views img {{ width:100%; border-radius:4px; opacity:.85; }} .views img:hover {{ opacity:1; }}
.ship h4 {{ margin:10px 0 2px; font-size:20px; }} .ship h4 span {{ font-size:13px; color:var(--accent); margin-left:8px; }}
.ship p {{ margin:0; color:#b6bdcc; }}
.lineup {{ width:100%; margin-top:20px; border-radius:10px; opacity:.95; }}
.ideas {{ display:grid; grid-template-columns:repeat(auto-fit,minmax(360px,1fr)); gap:22px; }}
.idea {{ background:#0d1019; border-radius:10px; padding:6px 20px 16px; box-shadow:0 0 0 1px #ffffff12; }}
.idea li {{ margin:8px 0; color:#c4cad8; }} .idea b {{ color:#fff; }}
.top3 {{ background:#10203a; border-radius:10px; padding:14px 20px; margin-bottom:22px; }}
footer {{ padding:26px 6vw 60px; color:#7d869b; font-size:14px; }}
@media (max-width:900px) {{ .cols, .ships {{ grid-template-columns:1fr; }} }}
</style></head><body>
<header>
  <h1>ALIEN FACTION PROPOSITIONS</h1>
  <p>Four evil alien factions for Grid Defenders. Each one has its own ship theme, so you can tell who you're fighting
  from the silhouette alone: <b>living beasts</b>, <b>perfect machines</b>, <b>flying scrap</b> and <b>black cathedrals</b>.
  Every faction comes with a concept painting, two sample ships built in Blender, and one voice line. Click any
  picture to see it full size. Pick the ones you like (one, a few, or all four as different acts of the campaign).</p>
</header>
<nav>{nav} <a class="env" href="#environment">Space environment ideas</a></nav>
{''.join(faction(f) for f in data['factions'])}
<section id="environment" style="--accent:#9fd3ff">
  <div class="head"><h2>Making space look better</h2>
  <p class="tag">Right now space is a black background, dots for stars, and a grey floor. Here's how to make it look finished.</p></div>
  <div class="top3"><h3>Where I'd start (biggest difference for the effort)</h3><ol>{''.join(f'<li>{E(t)}</li>' for t in env['top3'])}</ol></div>
  <div class="ideas">{ideas()}</div>
</section>
<footer>Made for Grid Defenders. Concept paintings: OpenAI images (gpt-image-2.6-sunburst). Ships: built by code in Blender
(<code>tools/blender/alien_ships.py</code>), game files in <code>assets/enemies3d/</code>. Voices: ElevenLabs stock library voices
plus effects (<code>tools/make_faction_voices.py</code>). All faction names and designs are original.</footer>
<script>
function play(k) {{
  document.querySelectorAll('audio').forEach(a => {{ a.pause(); a.currentTime = 0; }});
  document.getElementById('a_' + k).play();
}}
</script>
</body></html>
"""
(DIR / "index.html").write_text(page, encoding="utf-8")
print("wrote", DIR / "index.html")
