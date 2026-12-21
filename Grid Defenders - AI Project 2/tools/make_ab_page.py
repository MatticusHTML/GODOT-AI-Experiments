"""Builds design/ab_test/index.html: the remake test page (Hive Tyrant + Wobble's fishbowl ship, OLD vs A vs B).
Run with any Python 3:  python tools/make_ab_page.py   (pictures and clips are already in design/ab_test/)."""
import json, os, html

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(os.path.dirname(HERE), "design", "ab_test")
data = json.load(open(os.path.join(OUT, "ab_test.json"), encoding="utf-8"))

CSS = """
body{margin:0;background:#0b0f1c;color:#dfe7ff;font:16px/1.5 system-ui,Segoe UI,sans-serif}
main{max-width:1280px;margin:0 auto;padding:28px 24px 60px}
h1{font-size:30px;margin:0 0 4px}h2{font-size:23px;margin:40px 0 8px;border-bottom:1px solid #26304d;padding-bottom:6px}
h3{font-size:17px;margin:22px 0 6px;color:#9fb4ff}
p.lead{color:#a9b6d8;margin:0 0 18px}
.row{display:grid;grid-template-columns:repeat(3,1fr);gap:10px}
.row2{display:grid;grid-template-columns:repeat(2,1fr);gap:10px}
figure{margin:0;background:#121a30;border:1px solid #232d4a;border-radius:8px;overflow:hidden}
figure img,figure video{display:block;width:100%}
figcaption{padding:6px 10px;font-size:14px;color:#b9c5e6}
.tag{display:inline-block;font-weight:700;font-size:12px;padding:1px 7px;border-radius:9px;margin-right:6px}
.OLD{background:#39415c}.A{background:#c06a1e}.B{background:#6b4fd0}
.verdict{background:#141d36;border-left:4px solid #8a6bff;padding:12px 16px;border-radius:6px;margin:14px 0}
table{border-collapse:collapse;margin:8px 0}td,th{border:1px solid #2a3556;padding:5px 10px;text-align:left}
"""


def fig(src, cap, tag=None):
    t = f'<span class="tag {tag}">{tag}</span>' if tag else ""
    if src.endswith(".mp4"):
        media = f'<video src="{src}" controls loop muted playsinline></video>'
    else:
        media = f'<a href="{src}"><img src="{src}" loading="lazy"></a>'
    return f"<figure>{media}<figcaption>{t}{html.escape(cap)}</figcaption></figure>"


parts = [f"<h1>{html.escape(data['title'])}</h1><p class='lead'>{html.escape(data['lead'])}</p>"]
for sec in data["sections"]:
    parts.append(f"<h2>{html.escape(sec['title'])}</h2>")
    if sec.get("text"):
        parts.append(f"<p>{html.escape(sec['text'])}</p>")
    if sec.get("verdict"):
        parts.append(f"<div class='verdict'>{html.escape(sec['verdict'])}</div>")
    for grp in sec.get("groups", []):
        if grp.get("title"):
            parts.append(f"<h3>{html.escape(grp['title'])}</h3>")
        cls = "row" if len(grp["items"]) == 3 else "row2"
        parts.append(f"<div class='{cls}'>" + "".join(fig(i["src"], i["cap"], i.get("tag")) for i in grp["items"]) + "</div>")
    if sec.get("table"):
        rows = "".join("<tr>" + "".join(f"<td>{html.escape(str(c))}</td>" for c in r) + "</tr>" for r in sec["table"][1:])
        head = "".join(f"<th>{html.escape(c)}</th>" for c in sec["table"][0])
        parts.append(f"<table><tr>{head}</tr>{rows}</table>")
page = f"<!DOCTYPE html><html><head><meta charset='utf-8'><title>{html.escape(data['title'])}</title><style>{CSS}</style></head><body><main>{''.join(parts)}</main></body></html>"
open(os.path.join(OUT, "index.html"), "w", encoding="utf-8").write(page)
print("wrote", os.path.join(OUT, "index.html"))
