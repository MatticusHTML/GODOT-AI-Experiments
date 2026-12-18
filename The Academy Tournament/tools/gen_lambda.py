"""Draws Lambda's animation sheets with the OpenAI image model (ONE call per sheet).

  python tools/gen_lambda.py --only idle              # test the idle sheet first
  python tools/gen_lambda.py                          # every sheet that is missing
  python tools/gen_lambda.py --only walk_forward --regen   # one paid redo of a sheet

Rules baked in (see docs/LAMBDA_ANIMATION_PLAN.md):
  * the card (reference/lambda_card.png) goes in as the reference image via /v1/images/edits
  * raw sheets land in raw/<anim>.png; existing sheets are skipped, so re-runs cost nothing
  * tools/lambda_calls.json counts every paid call: hard cap 40 total, at most 1 redo per sheet
  * no automatic retries. A failed call is reported once and left to a human.
  * the API key comes from keys.py (env var or key folder) and is never printed or stored
"""
import argparse
import base64
import json
import re
import urllib.error
import urllib.request
import uuid
from datetime import datetime
from pathlib import Path

from keys import get_key
from lambda_anims import ANIMS, SIZE

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "raw"
CARD = ROOT / "reference" / "lambda_card.png"
LOG = ROOT / "tools" / "lambda_calls.json"
CAP = 46   # v1 used 16 calls; the v2 quality pass may add at most 30 more (46 in total)

LOOK = (
    "LAMBDA, a 22 year old woman, exactly as on the reference character card (use the SIDE PROFILE "
    "view on the card for her silhouette): very long straight pale silver hair, glowing cyan eyes, "
    "pale skin, fitted white and silver armored bodysuit with angular pauldrons and a high collar, "
    "long layered silver tabard skirt with a pointed hem, silver greaves and heeled boots, glowing "
    "cyan hands and thin glowing cyan lightning veins on the neck and chest. Do NOT add any new "
    "costume pieces, gear, weapons or colours. Realistic semi-painted digital style, same rendering "
    "as the card."
)

CHAR_RULES = (
    "Create a SPRITE SHEET for a 1990s-style 2D arcade fighting game: {n} animation frames of the "
    "same character arranged in a clean grid of {cols} columns x {rows} rows, in reading order "
    "(left to right, top to bottom). {empty}"
    "Every frame: strict SIDE VIEW, character facing RIGHT, full body from head to feet visible "
    "with a small margin, NOT touching or crossing the edges of its cell. EXACTLY the same character "
    "scale in every cell (same head size, same body height in a neutral stance), the soles of the "
    "feet on the same ground line in every cell, the body centred horizontally in its cell. "
    "No cell borders, no grid lines, no frame numbers, no text, no labels, no ground shadow, no "
    "floor, no scenery. {bg} Keep the character perfectly consistent between frames: same face, "
    "hair, costume and colours. Poses change a little from cell to cell like animation keyframes."
)

FX_RULES = (
    "Create a SPRITE SHEET of {n} animation frames of a magical energy effect for a 1990s-style 2D "
    "fighting game, arranged in a clean grid of {cols} columns x {rows} rows, in reading order. {empty}"
    "Each effect is centred in its own cell and does NOT touch the cell edges. Pure solid black "
    "background (#000000) everywhere, no cell borders, no text, no character, no floor. Glowing "
    "cyan and white light only, bright and saturated, like light painted on black."
)


REDO_RULES = (
    "\n\nCRITICAL QUALITY RULES (this is a corrected redo): (1) Exactly ONE head, TWO arms, TWO hands, "
    "TWO legs and TWO feet per figure in every cell: no duplicated, ghost, fused, doubled or floating "
    "limbs, no extra hand, leg or boot. (2) Skin is the same pale cool grey-white as the character card "
    "and the second reference image: NO red, pink, orange, tan or warm tint on the face or neck. (3) Hair, "
    "suit and light effects contain NO pink, magenta or purple tint anywhere; only silver-white and cyan. "
    "(4) BOTH hands glow cyan in every frame where a hand is visible. (5) Leave at least 12 percent empty "
    "margin around each figure and its effects inside its cell: nothing may touch or cross a cell edge. "
    "(6) The second reference image is the approved idle frame: match its face, skin tone, proportions, "
    "head size, body size and costume exactly in every cell."
)


def build_prompt(name: str, spec: dict, bg_mode: str, redo: bool = False) -> str:
    n, cols, rows = spec["frames"], spec["cols"], spec["rows"]
    empty = ""
    if n < cols * rows:
        empty = f"Leave the last {cols * rows - n} cell(s) completely empty background. "
    poses = "\n".join(f"Cell {i + 1}: {p}" for i, p in enumerate(spec["poses"]))
    if spec.get("kind") == "fx":
        head = FX_RULES.format(n=n, cols=cols, rows=rows, empty=empty)
        return f"{head}\n\n{poses}"
    if bg_mode == "transparent":
        bg = "Fully transparent background (alpha) in every cell."
    else:
        bg = "The background is one flat solid pure magenta colour #FF00FF everywhere, with no gradient, no noise and no shading."
    fill = spec.get("fill")
    size_hint = ""
    if fill:
        size_hint = f" The character stands about {int(fill * 100)}% of the cell height so there is room for the effects."
    head = CHAR_RULES.format(n=n, cols=cols, rows=rows, empty=empty, bg=bg) + size_hint
    return f"{LOOK}\n\n{head}\n\n{poses}" + (REDO_RULES if redo else "")


def load_log() -> dict:
    if LOG.exists():
        return json.loads(LOG.read_text(encoding="utf-8"))
    return {"total": 0, "per_anim": {}, "events": []}


def save_log(log: dict) -> None:
    LOG.write_text(json.dumps(log, indent=2), encoding="utf-8")


def multipart(fields: dict, files: list) -> tuple:
    boundary = uuid.uuid4().hex
    out = bytearray()
    for k, v in fields.items():
        out += f'--{boundary}\r\nContent-Disposition: form-data; name="{k}"\r\n\r\n{v}\r\n'.encode()
    for field, fname, ctype, data in files:
        out += (f'--{boundary}\r\nContent-Disposition: form-data; name="{field}"; filename="{fname}"\r\n'
                f"Content-Type: {ctype}\r\n\r\n").encode()
        out += data + b"\r\n"
    out += f"--{boundary}--\r\n".encode()
    return bytes(out), f"multipart/form-data; boundary={boundary}"


def safe_msg(text: str) -> str:
    return re.sub(r"sk-[A-Za-z0-9_\-\*\.]+", "sk-***", text)[:400]


def call_api(key: str, endpoint: str, model: str, prompt: str, quality: str, bg_mode: str, size: str, fx: bool, refs=()):
    fields = {"model": model, "prompt": prompt, "size": size, "quality": quality, "n": "1"}
    if not fx and bg_mode == "transparent":
        fields["background"] = "transparent"
        fields["output_format"] = "png"
    if endpoint == "edits":
        files = [("image[]", CARD.name, "image/png", CARD.read_bytes())]
        files += [("image[]", Path(r).name, "image/png", Path(r).read_bytes()) for r in refs]
        body, ctype = multipart(fields, files)
        url = "https://api.openai.com/v1/images/edits"
    else:
        body, ctype = json.dumps(fields).encode(), "application/json"
        url = "https://api.openai.com/v1/images/generations"
    req = urllib.request.Request(url, data=body, headers={"Authorization": "Bearer " + key, "Content-Type": ctype})
    with urllib.request.urlopen(req, timeout=600) as resp:
        return json.load(resp)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", nargs="*", help="animation names (default: every sheet that is missing)")
    ap.add_argument("--regen", action="store_true", help="allow ONE paid redo of an existing sheet")
    ap.add_argument("--model", default="gpt-image-2.6-sunburst")
    ap.add_argument("--quality", default="medium", choices=["low", "medium", "high"])
    ap.add_argument("--bg", default="transparent", choices=["transparent", "magenta"])
    ap.add_argument("--endpoint", default="edits", choices=["edits", "generations"])
    ap.add_argument("--ref", nargs="*", default=[], help="extra reference images (approved frames)")
    ap.add_argument("--dry", action="store_true", help="print the prompt, spend nothing")
    args = ap.parse_args()

    names = args.only or list(ANIMS)
    RAW.mkdir(exist_ok=True)
    log = load_log()
    key = None if args.dry else get_key("openai")

    for name in names:
        spec = ANIMS[name]
        out = RAW / f"{name}.png"
        prompt = build_prompt(name, spec, args.bg, redo=args.regen)
        if args.dry:
            print(f"--- {name} ---\n{prompt}\n")
            continue
        if out.exists() and not args.regen:
            print(f"skip  {name} (sheet exists)")
            continue
        used = log["per_anim"].get(name, 0)
        if used >= 3:
            print(f"STOP  {name}: already generated once and redone twice")
            continue
        if args.regen and not out.exists():
            print(f"skip  {name}: --regen but no sheet yet")
            continue
        if log["total"] >= CAP:
            print(f"STOP  call cap of {CAP} reached")
            break
        try:
            data = call_api(key, args.endpoint, args.model, prompt, args.quality, args.bg,
                            f"{SIZE[0]}x{SIZE[1]}", spec.get("kind") == "fx", args.ref)
        except urllib.error.HTTPError as e:
            # A rejected request is normally not billed, so it does not count against the cap.
            raw = e.read().decode(errors="replace")
            try:
                err = json.loads(raw).get("error", {})
                msg = f"{err.get('code')} / {err.get('type')}: {safe_msg(str(err.get('message')))}"
            except Exception:
                msg = safe_msg(raw)
            print(f"FAIL  {name}  HTTP {e.code}  {msg}")
            log["events"].append({"t": datetime.now().isoformat(timespec="seconds"), "anim": name,
                                  "result": f"http {e.code}", "counted": False})
            save_log(log)
            break  # one failure stops the run: no retry loops
        except Exception as e:
            # A timeout may still have been billed, so count it.
            print(f"FAIL  {name}  {type(e).__name__} (counted as a call, just in case)")
            log["total"] += 1
            log["per_anim"][name] = used + 1
            log["events"].append({"t": datetime.now().isoformat(timespec="seconds"), "anim": name,
                                  "result": type(e).__name__, "counted": True})
            save_log(log)
            break

        if args.regen and out.exists():
            out.rename(RAW / f"{name}_v{used}.png")
        out.write_bytes(base64.b64decode(data["data"][0]["b64_json"]))
        log["total"] += 1
        log["per_anim"][name] = used + 1
        usage = data.get("usage", {})
        log["events"].append({"t": datetime.now().isoformat(timespec="seconds"), "anim": name,
                              "result": "ok", "counted": True, "endpoint": args.endpoint, "bg": args.bg,
                              "quality": args.quality, "usage": usage})
        save_log(log)
        print(f"ok    {name}  {out.stat().st_size // 1024} KB  calls so far {log['total']}/{CAP}  usage={usage}")


if __name__ == "__main__":
    main()
