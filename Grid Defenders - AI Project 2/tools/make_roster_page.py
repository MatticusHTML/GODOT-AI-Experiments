"""Builds design/alien_factions/roster.html (the "Enemy Roster" page) from roster.json and data/chatter.json.
Every unit's render, the enemy radio voices (with play buttons) and Grid Control. Run with any Python 3.
"""
import html
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DIR = ROOT / "design" / "alien_factions"
roster = json.loads((DIR / "roster.json").read_text(encoding="utf-8"))
chat = json.loads((ROOT / "data" / "chatter.json").read_text(encoding="utf-8"))
E = html.escape
VOICE = "radio/"

# copy the radio clips and portraits next to the page, so it works wherever it is opened
import shutil
(DIR / "radio").mkdir(exist_ok=True)
for sid, s in chat["speakers"].items():
    for moment in s["lines"]:
        shutil.copyfile(ROOT / "assets" / "voices" / "chatter" / f"{sid}_{moment}.ogg", DIR / "radio" / f"{sid}_{moment}.ogg")
    shutil.copyfile(ROOT / "assets" / "portraits" / f"{sid}.webp", DIR / "radio" / f"{sid}.webp")


def voice_rows(sid):
    s = chat["speakers"][sid]
    rows = ""
    for moment, line in s["lines"].items():
        rows += (f'<li><button onclick="play(\'{sid}_{moment}\')">&#9654;</button><span>{E(line)}</span>'
                 f'<audio id="a_{sid}_{moment}" src="{VOICE}{sid}_{moment}.ogg" preload="none"></audio></li>')
    return f"""<div class="voice">
      <img src="radio/{sid}.webp" alt="">
      <div><h3>{E(s['callsign'])} <small>{E(s['name'])}</small></h3><ul>{rows}</ul></div></div>"""


def faction(f):
    groups = {}
    for u in f["units"]:
        groups.setdefault(u["group"], []).append(u)
    out = ""
    for g, units in groups.items():
        cards = "".join(f"""
        <div class="card"><a href="ships/{u['key']}_hero.jpg" target="_blank"><img src="ships/{u['key']}_hero.jpg" alt=""></a>
          <h4>{E(u['name'])}</h4><b>{E(u['role'])}</b><p>{E(u['text'])}</p></div>""" for u in units)
        out += f"<h3>{E(g)} ({len(units)})</h3><div class='grid'>{cards}</div>"
    return f"""
  <section id="{f['key']}" style="--accent:{f['accent']}">
    <h2>{E(f['name'])}</h2><p class="tag">{E(f['mission'])}  |  {len(f['units'])} units</p>
    {voice_rows(f['voice'])}
    {out}
  </section>"""


page = f"""<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><title>Grid Defenders - Enemy Roster</title>
<meta name="viewport" content="width=device-width, initial-scale=1">
<style>
:root {{ color-scheme: dark; }}
body {{ margin:0; background:#07080d; color:#dfe4ee; font:16px/1.5 "Segoe UI", Bahnschrift, sans-serif; }}
header {{ padding:40px 6vw 18px; background:linear-gradient(#141a2e,#07080d); }}
header h1 {{ margin:0; font:800 40px Bahnschrift, sans-serif; }}
header p {{ max-width:900px; color:#aab3c5; }}
nav {{ position:sticky; top:0; z-index:5; background:#07080dee; padding:12px 6vw; border-bottom:1px solid #1d2335; }}
nav a {{ margin-right:22px; font-weight:700; text-decoration:none; }}
section {{ padding:30px 6vw 40px; border-bottom:1px solid #1d2335; }}
h2 {{ margin:0; font:800 34px Bahnschrift, sans-serif; color:var(--accent); }}
.tag {{ margin:2px 0 14px; color:#aab3c5; }}
h3 {{ margin:26px 0 10px; font-size:14px; letter-spacing:1.5px; text-transform:uppercase; color:var(--accent); }}
h3 small {{ color:#8892a8; letter-spacing:0; text-transform:none; font-size:13px; margin-left:8px; }}
.grid {{ display:grid; grid-template-columns:repeat(auto-fill,minmax(260px,1fr)); gap:16px; }}
.card {{ background:#0d1019; border-radius:10px; padding:10px; box-shadow:0 0 0 1px #ffffff12; }}
.card img {{ width:100%; border-radius:6px; }}
.card h4 {{ margin:8px 0 0; font-size:19px; }} .card b {{ color:var(--accent); font-size:13px; }}
.card p {{ margin:4px 0 0; color:#b6bdcc; font-size:14px; }}
.voice {{ display:flex; gap:20px; background:#0f1320; border-radius:10px; padding:16px; border-left:4px solid var(--accent); }}
.voice img {{ width:150px; height:150px; border-radius:6px; flex:none; }}
.voice h3 {{ margin:0 0 6px; }}
.voice ul {{ list-style:none; margin:0; padding:0; columns:2; column-gap:24px; }}
.voice li {{ display:flex; gap:8px; align-items:flex-start; margin:0 0 6px; break-inside:avoid; }}
.voice button {{ flex:none; border:0; border-radius:6px; background:var(--accent); color:#000; font-weight:800; cursor:pointer;
  padding:3px 9px; }}
@media (max-width:900px) {{ .voice ul {{ columns:1; }} .voice {{ flex-direction:column; }} }}
</style></head><body>
<header><h1>ENEMY ROSTER</h1>
<p>The two factions you picked, fully built: 10 ships, 3 land vehicles and 3 turrets each, all made in Blender and
already flying in the game. Mission 1 is Earth against the Vhorr Brood; Mission 2 is the Moon against the Null Concord.
Press play to hear each enemy and Grid Control on the radio. Click a picture to see it full size.</p></header>
<nav>{" ".join(f'<a href="#{f["key"]}" style="color:{f["accent"]}">{E(f["name"])}</a>' for f in roster["factions"])}
<a href="#control" style="color:#4fa3ff">Grid Control</a></nav>
{"".join(faction(f) for f in roster["factions"])}
<section id="control" style="--accent:#4fa3ff"><h2>Grid Control</h2><p class="tag">Your side's mission control</p>
{voice_rows("control")}</section>
<script>
function play(k) {{
  document.querySelectorAll('audio').forEach(a => {{ a.pause(); a.currentTime = 0; }});
  document.getElementById('a_' + k).play();
}}
</script>
</body></html>
"""
(DIR / "roster.html").write_text(page, encoding="utf-8")
print("wrote", DIR / "roster.html")
