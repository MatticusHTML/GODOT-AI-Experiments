"""Builds design/report/index.html: the overview of the big overhaul (painted roster, enemy factions, Earth,
weapons, lore ideas and the self-review). Run with any Python 3.

    python tools/make_report_page.py                 the page next to its pictures (opened by "Overhaul Report.bat")
    python tools/make_report_page.py --single FILE   also one self-contained file with the pictures inside, to send around
"""
import base64
import html
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DIR = ROOT / "design" / "report"
E = html.escape

chars = json.loads((ROOT / "data" / "characters.json").read_text(encoding="utf-8"))
lore = json.loads((ROOT / "design" / "lore" / "lore_ideas.json").read_text(encoding="utf-8"))
lore_by_id = {p["id"]: p for p in lore["pilots"]}
seats = {c["id"]: c for c in lore["civilizations"]}
units = re.findall(r'"(\w+)":\s*\{"faction": "(\w+)", "model": "(\w+)", "kind": "(\w+)".*?"name": "([^"]+)"',
                   (ROOT / "scripts" / "units.gd").read_text(encoding="utf-8"))
weapons = {}
for m in re.finditer(r'"(\w+)": \{"name": "([^"]+)", "blurb": "([^"]+)",\s*"c1": Color\("(#\w+)"\), "c2": Color\("(#\w+)"\)',
                     (ROOT / "scripts" / "weapons.gd").read_text(encoding="utf-8")):
    weapons[m.group(1)] = {"name": m.group(2), "blurb": m.group(3), "c1": m.group(4), "c2": m.group(5)}

# the portraits sit next to the page, so it works wherever the folder is opened from
import shutil
(DIR / "img").mkdir(parents=True, exist_ok=True)
for c in chars:
    shutil.copyfile(ROOT / "assets" / "portraits" / f"{c['id']}.webp", DIR / "img" / f"face_{c['id']}.webp")

SINGLE = None
if "--single" in sys.argv:
    SINGLE = Path(sys.argv[sys.argv.index("--single") + 1])


def build(inline: bool) -> str:
    def src(rel: str) -> str:
        """A picture's address: a relative path for the page in the game folder, or the picture itself for the single file."""
        if not inline:
            return rel
        p = (DIR / rel).resolve()
        kind = {"jpg": "jpeg", "webp": "webp", "png": "png"}[p.suffix[1:]]
        return f"data:image/{kind};base64," + base64.b64encode(p.read_bytes()).decode()

    def img(rel: str, alt: str = "", cls: str = "") -> str:
        c = f' class="{cls}"' if cls else ""
        if inline:
            return f'<img{c} loading="lazy" src="{src(rel)}" alt="{E(alt)}">'
        return f'<a href="{rel}" target="_blank"><img{c} loading="lazy" src="{rel}" alt="{E(alt)}"></a>'

    # ---- roster
    roster = ""
    for c in chars:
        w = weapons.get(c["id"], {"name": "?", "blurb": "", "c1": "#fff", "c2": "#fff"})
        seat = seats.get(lore_by_id.get(c["id"], {}).get("home_seat", ""), {}).get("name", "")
        roster += f"""
      <div class="card ship">
        <div class="who">{img(f"img/face_{c['id']}.webp", c['callsign'], "face")}
          <div><b>{E(c['callsign'])}</b><span>{E(c['name'])}</span><span class="dim">{E(c['species'])} &middot; {E(c['ship']['name'])}, {E(c['ship']['class'])}</span>
          <span class="dim">Suggested home: {E(seat)}</span></div></div>
        <div class="ba"><figure>{img(f"img/ship_{c['id']}_before.jpg", "before")}<figcaption>before</figcaption></figure>
          <figure>{img(f"img/ship_{c['id']}_after.jpg", "after")}<figcaption>now</figcaption></figure></div>
        <div class="weapon"><i style="background:linear-gradient(90deg,{w['c1']},{w['c2']})"></i>
          <div><b>{E(w['name'])}</b><span>{E(w['blurb'])}</span></div></div>
        {img(f"img/weapon_{c['id']}.jpg", "weapon in the game", "wshot")}
      </div>"""

    # ---- enemies
    def faction(fid: str) -> str:
        out = ""
        for key, f, _model, kind, name in units:
            if f == fid:
                out += f'<figure class="unit">{img(f"img/unit_{key}.jpg", name)}<figcaption><b>{E(name)}</b> <span class="dim">{E(kind)}</span></figcaption></figure>'
        return out

    # ---- lore
    seat_rows = "".join(
        f"<tr><td><b>{E(c['name'])}</b><br><span class='dim'>{E(c['kind'])} &middot; {E(c['joined'])}</span></td>"
        f"<td>{E(c['what_they_are_like'])}</td><td>{E(c['pilot_names'])}</td></tr>" for c in lore["civilizations"])
    timeline = "".join(f"<li><b>{E(a)}</b> {E(b)}</li>" for a, b in lore["timeline"])
    tones = "".join(
        f"""<div class="card tone"><h4>{E(t['name'])}</h4><p class="dim">{E(t['style'])}</p><p>{E(t['pitch'])}</p>
        <p class="quote">{E(t['sample_line'])}</p><p><b>Who shines:</b> {E(t['who_shines'])}</p>
        <p><b>Watch out:</b> {E(t['watch_out'])}</p><p class="dim">{E(t['fit_with_current_game'])}</p></div>""" for t in lore["tones"])
    acts = "".join(
        f"""<div class="act"><span>ACT {a['act']}</span><b>{E(a['name'])}</b><i>{E(a['status'])}</i><p>{E(a['what'])}</p></div>"""
        for a in lore["campaign"])
    choices = "".join(f"<li><b>{E(c['choice'])}.</b> {E(c['why'])}<br><span class='dim'>{E(c['options'])}</span></li>"
                      for c in lore["first_choices"])
    picks = lore["suggested_set"]["picks"]
    pilots = ""
    for c in chars:
        p = lore_by_id.get(c["id"])
        if not p:
            continue
        ideas = ""
        for i in p["ideas"]:
            star = ' <em class="pick">in the suggested set</em>' if picks.get(c["id"]) == i["option"] else ""
            ideas += f"""<div class="idea"><h5><span>{E(i['option'])}</span>{E(i['title'])}{star}</h5>
            <p class="pickif">{E(i['pick_if'])}</p><p>{E(i['hook'])}</p>
            <details><summary>Faction, why they fly, ties, what it sets up</summary>
            <p><b>Faction:</b> {E(i['faction'])}</p><p><b>Why they fly:</b> {E(i['why_they_fly'])}</p>
            <p><b>Tie:</b> {E(i['tie'])}</p><p><b>Sets up:</b> {E(i['sets_up'])}</p></details></div>"""
        pilots += f"""<div class="pilot" id="lore-{c['id']}"><div class="who">{img(f"img/face_{c['id']}.webp", c['callsign'], "face big")}
          <div><b>{E(c['callsign'])}</b><span>{E(c['name'])} &middot; {E(c['species'])} &middot; {E(c['role'])}</span>
          <span class="dim">In the game now: {E(p['in_the_game_now'])}</span></div></div><div class="ideas">{ideas}</div></div>"""
    jump = " ".join(f'<a href="#lore-{c["id"]}">{E(c["callsign"])}</a>' for c in chars)

    return f"""<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Grid Defenders: Overhaul Report</title>
<style>
:root {{ --bg:#0b1020; --panel:#141b31; --line:#26304f; --text:#e6ebf7; --dim:#93a0c0; --accent:#39e0c8; --warm:#ffb02e; }}
* {{ box-sizing:border-box; }}
body {{ margin:0; background:var(--bg); color:var(--text); font:16px/1.55 "Segoe UI",system-ui,sans-serif; }}
nav {{ position:sticky; top:0; z-index:5; background:rgba(11,16,32,.94); border-bottom:1px solid var(--line); padding:10px 20px;
  display:flex; gap:18px; flex-wrap:wrap; }}
nav a, .jump a {{ color:var(--accent); text-decoration:none; font-size:14px; }}
main {{ max-width:1500px; margin:0 auto; padding:0 20px 80px; }}
header {{ padding:56px 0 24px; }}
h1 {{ font-size:44px; margin:0 0 8px; letter-spacing:.5px; }}
h2, .pilot {{ scroll-margin-top:56px; }}
h2 {{ font-size:28px; margin:64px 0 6px; padding-top:12px; border-top:1px solid var(--line); }}
h3 {{ font-size:20px; margin:32px 0 10px; color:var(--accent); }}
h4 {{ margin:0 0 4px; font-size:18px; }}
p {{ margin:8px 0; }} .dim {{ color:var(--dim); font-size:14px; }} .lead {{ font-size:19px; max-width:980px; }}
img {{ max-width:100%; display:block; border-radius:6px; }}
.tiles {{ display:grid; grid-template-columns:repeat(auto-fit,minmax(170px,1fr)); gap:12px; margin:24px 0; }}
.tile {{ background:var(--panel); border:1px solid var(--line); border-radius:10px; padding:14px 16px; }}
.tile b {{ display:block; font-size:30px; color:var(--accent); }}
.grid {{ display:grid; gap:16px; }}
.g2 {{ grid-template-columns:repeat(auto-fit,minmax(520px,1fr)); }}
.g3 {{ grid-template-columns:repeat(auto-fit,minmax(380px,1fr)); }}
.g4 {{ grid-template-columns:repeat(auto-fit,minmax(250px,1fr)); }}
.card {{ background:var(--panel); border:1px solid var(--line); border-radius:10px; padding:14px; }}
.who {{ display:flex; gap:12px; align-items:center; margin-bottom:10px; }}
.who div {{ display:flex; flex-direction:column; }} .who b {{ font-size:19px; color:var(--warm); letter-spacing:1px; text-transform:uppercase; }}
.face {{ width:64px; height:64px; object-fit:cover; border-radius:8px; border:1px solid var(--line); }} .face.big {{ width:92px; height:92px; }}
.ba {{ display:grid; grid-template-columns:1fr 1fr; gap:8px; }}
figure {{ margin:0; }} figcaption {{ font-size:13px; color:var(--dim); padding:4px 2px; }}
.weapon {{ display:flex; gap:10px; align-items:center; margin:10px 0; }}
.weapon i {{ flex:0 0 46px; height:14px; border-radius:7px; box-shadow:0 0 12px rgba(255,255,255,.25); }}
.weapon div {{ display:flex; flex-direction:column; }} .weapon span {{ font-size:14px; color:var(--dim); }}
.unit img {{ background:#0a0f20; }}
.act {{ background:var(--panel); border:1px solid var(--line); border-left:4px solid var(--accent); border-radius:8px; padding:12px 14px; }}
.act span {{ font-size:12px; color:var(--dim); letter-spacing:2px; display:block; }} .act b {{ font-size:19px; }}
.act i {{ display:block; font-size:13px; color:var(--warm); font-style:normal; }}
table {{ border-collapse:collapse; width:100%; }} td {{ border-top:1px solid var(--line); padding:10px 12px 10px 0; vertical-align:top; font-size:15px; }}
.quote {{ border-left:3px solid var(--warm); padding-left:10px; font-style:italic; }}
.pilot {{ border-top:1px solid var(--line); padding:26px 0 8px; }}
.ideas {{ display:grid; grid-template-columns:repeat(auto-fit,minmax(340px,1fr)); gap:14px; }}
.idea {{ background:var(--panel); border:1px solid var(--line); border-radius:10px; padding:14px; }}
.idea h5 {{ margin:0 0 6px; font-size:17px; }} .idea h5 span {{ display:inline-block; width:26px; height:26px; line-height:26px; text-align:center;
  background:var(--accent); color:#04201c; border-radius:50%; margin-right:8px; font-size:14px; }}
.pickif {{ color:var(--warm); font-size:14px; }} .pick {{ font-size:12px; color:#04201c; background:var(--warm); border-radius:10px; padding:1px 8px; font-style:normal; margin-left:6px; }}
details {{ margin-top:8px; font-size:15px; }} summary {{ cursor:pointer; color:var(--accent); font-size:14px; }}
ul.plain {{ padding-left:20px; }} ul.plain li {{ margin:8px 0; }}
.jump {{ display:flex; gap:12px; flex-wrap:wrap; margin:10px 0 0; }}
.good li::marker {{ color:var(--accent); }} .todo li::marker {{ color:var(--warm); }}
</style></head><body>
<nav><a href="#roster">The 16 ships</a><a href="#weapons">Weapons</a><a href="#enemies">Enemy factions</a><a href="#earth">Earth</a>
<a href="#lore">Lore ideas</a><a href="#review">My own review</a><a href="#next">Your calls</a></nav>
<main>
<header><h1>Grid Defenders: Overhaul Report</h1>
<p class="lead">A multi-planet defense force that different civilizations donate their specialists to: a team of heroic types willing to defend all.
This page shows everything from the big overhaul in one place. Nothing here cost any ElevenLabs or OpenAI credits: it was all Blender and Godot time.</p>
<div class="tiles">
<div class="tile"><b>16 / 16</b>pilot ships painted</div>
<div class="tile"><b>32 / 32</b>enemy units painted</div>
<div class="tile"><b>57</b>Earth models built</div>
<div class="tile"><b>16</b>unique weapons</div>
<div class="tile"><b>48</b>lore ideas, 3 per pilot</div>
<div class="tile"><b>39 / 39</b>play-through checks pass</div>
</div>
<h3>The campaign you described</h3>
<div class="grid g4">{acts}</div>
</header>

<h2 id="roster">The full Grid Defenders roster, painted</h2>
<p class="lead">Every ship now has baked paint: panel lines, wear, grime, and shading in the creases. Each pilot's wear fits who they are:
rust and mismatched plates for Wrench, red Mars dust for Dust Devil, glowing fractures for Chime's crystal ship, clean racing paint for Redline.
Each card also shows the ship's own weapon, firing in the game.</p>
<div class="grid g3">{roster}</div>

<h2 id="weapons">A unique shot for every ship</h2>
<p class="lead">No two ships fire the same thing any more. Each weapon has its own shape, color, movement, sound and hit effect: slugs, weaving ribbons,
tumbling boulders, pixel blocks, homing darts, spinning crescents, flak that bursts, chain lightning, rockets, expanding rings, bubbles, a lance, a fan,
a scatter of scrap, drills and crystal shards. They are balanced by a formula so that total damage per second is about equal, and wingmen fire a smaller volley of their own weapon.</p>
{img("img/weapons_sheet.jpg", "all 16 weapons")}
<p class="dim">Each shot is shown from behind (how you see it in the game) and from the side. The weapon name and a one-line description also show on the squad select screen.</p>
<div class="grid g2" style="margin-top:16px">{img("img/squad_select.jpg", "squad select")}{img("img/game_m2_swarm.jpg", "mission 2")}</div>

<h2 id="enemies">Both enemy factions, painted</h2>
<h3>The Vhorr Brood: cracked chitin, veined flesh, pitted bone</h3>
<div class="grid g4">{faction("brood")}</div>
<h3>The Null Concord: black glass with glowing circuit traces</h3>
<div class="grid g4">{faction("null")}</div>
<h3>In the game</h3>
<div class="grid g2">{img("img/game_m1_swarm.jpg")}{img("img/game_m1_carrier.jpg")}{img("img/game_m1_heavy.jpg")}{img("img/game_m2_boss.jpg")}</div>

<h2 id="earth">Earth is a place now</h2>
<p class="lead">Mission 1 used to be a flat green floor. Now the squad flies down a valley with hills and mountains on both sides, lakes in the hollows,
a patchwork of farm fields, forests, towns with churches and water towers, and a city of towers. A highway follows the valley with traffic on it, side streets cross it in towns,
and the invasion has left its marks: craters, crashed spore pods, burning houses and Grid flak guns. The valley floor under your flight path stays low,
so nothing blocks you and ground enemies still stand where you can hit them.</p>
<div class="grid g2">
<figure>{img("img/earth_before.jpg", "before")}<figcaption>Before: the flat floor</figcaption></figure>
<figure>{img("img/earth_start.jpg", "now")}<figcaption>Now: leaving the base</figcaption></figure>
<figure>{img("img/earth_takeoff.jpg")}<figcaption>The takeoff cutscene, with the valley behind it</figcaption></figure>
<figure>{img("img/earth_country.jpg")}<figcaption>Toward the city</figcaption></figure>
<figure>{img("img/earth_city.jpg")}<figcaption>Through the city</figcaption></figure>
<figure>{img("img/earth_city_high.jpg")}<figcaption>The city from above</figcaption></figure>
<figure>{img("img/earth_town_high.jpg")}<figcaption>A town from above</figcaption></figure>
<figure>{img("img/earth_country_high.jpg")}<figcaption>Farmland, a turbine and the highway</figcaption></figure>
</div>
<h3>The 57 Earth models</h3>
<p>20 buildings, 10 vehicles, 11 trees and rocks, 7 road pieces and 9 others (war damage, a radar, a flak gun, a sailboat). They are simpler than the ships on purpose, as you asked:
flat colors, lit windows, one mesh each, so hundreds can be on screen at once. The game draws them in batches and still runs at the monitor's full frame rate on this PC.</p>
{img("img/earth_models.jpg", "all Earth models")}

<h2 id="lore">Lore: three ideas for every character</h2>
<p class="lead">You said the characters represent the factions humanity has aligned with over time, and that you want to give direction. So nothing here is decided and none of it is in the game yet.
It is a menu: a suggested frame for the alliance, then three different ideas (A, B, C) for each pilot, each with a one-line "pick this if".
The full write-up with more detail is in <b>design/lore/LORE_IDEAS.md</b>.</p>

<h3>The suggested frame: what "the Grid" is</h3>
<p>{E(lore['history'])}</p>
<p class="quote">{E(lore['the_rule'])}</p>
<p>{E(lore['the_seat'])}</p>
<h3>The ten Seats, and who each one sent</h3>
<div class="card"><table>{seat_rows}</table></div>
<div class="grid g2"><div><h3>A short timeline</h3><ul class="plain">{timeline}</ul></div>
<div><h3>Three tones to choose from</h3><p class="dim">{E(lore['tone_recommendation'])}</p></div></div>
<div class="grid g3">{tones}</div>

<h3>The pilots</h3>
<p class="dim">{E(lore['mixing_notes'][0])} {E(lore['suggested_set']['note'])}</p>
<div class="jump">{jump}</div>
{pilots}

<h2 id="review">My own review of this work</h2>
<p class="lead">You asked me to review my own work afterwards. I looked at every painted model, every weapon, and both missions in the game. This is what I found.</p>
<div class="grid g2">
<div class="card"><h4>Found and fixed</h4><ul class="plain good">
<li>Earth's colors came out pale and washed out the first time. Fixed, and the before and after are very different.</li>
<li>A stretch of the valley was under water because the land was not lined up with the flight path. Fixed.</li>
<li>The highway ran straight through the launch base. It now stops at the base.</li>
<li>Traffic drove faster on a fast monitor. Car speed no longer depends on frame rate.</li>
<li>Prism's Kite looked like bathroom tiles. Re-painted with larger panels.</li>
<li>The Null's circuits looked like brick walls. Re-painted with long traces and fewer lit zones.</li>
<li>Chime's crystal ship was painted like metal. It now has its own crystal look with glowing fractures.</li>
<li>The weapon name on the squad screen sat on top of the turntable ring. Moved, and the weapon's description added.</li>
<li>Earth models that carry marker points could silently fail to show up. Fixed, and signs, wrecks, flak guns and fuel tanks were added to the scenery.</li>
</ul></div>
<div class="card"><h4>Still weak: what I would improve next</h4><ul class="plain todo">
<li><b>The Moon now looks bare next to Earth.</b> It needs the same treatment: craters, ridges, and Null structures on the ground.</li>
<li><b>Null circuit traces</b> still read a little like lit bricks up close. Hand-placed circuit patterns would beat the generated ones.</li>
<li><b>The Brood's Hive Spire</b> has a checkerboard of bone and chitin that looks artificial.</li>
<li><b>Enemies are harder to spot</b> against the busier Earth. The Hive Tyrant boss in particular looks small and pale. Bigger, darker, or outlined would help.</li>
<li><b>Scenery is for looks only.</b> You cannot crash into a tower, buildings cast no shadows, and distant models appear at about 900 meters (haze hides most of it).</li>
<li><b>Weapon balance is by formula.</b> It needs your hands on it to say which ones feel good and which feel weak.</li>
<li><b>Some Earth models are not placed yet:</b> the bridge, the crossroad piece and a few others.</li>
<li><b>Lore is only on this page.</b> Once you pick, it can go into briefings, squad select and new radio lines.</li>
</ul></div></div>

<h2 id="next">Your calls</h2>
<p class="lead">Five choices that unlock the most, in the order the lore write-up suggests:</p>
<ol class="plain">{choices}</ol>
<p class="dim">To play: double-click <b>Play.bat</b> in the game folder. To rebuild this page: <b>tools/make_report_page.py</b>.</p>
</main></body></html>
"""


DIR.mkdir(parents=True, exist_ok=True)
(DIR / "index.html").write_text(build(False), encoding="utf-8")
print("wrote", DIR / "index.html")
if SINGLE:
    SINGLE.parent.mkdir(parents=True, exist_ok=True)
    SINGLE.write_text(build(True), encoding="utf-8")
    print("wrote", SINGLE, round(SINGLE.stat().st_size / 1e6, 1), "MB")
