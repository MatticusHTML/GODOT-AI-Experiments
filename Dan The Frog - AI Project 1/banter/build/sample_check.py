"""A sampled speech-to-text check of the new clips (the free checks run on every clip; this one costs credits, so it samples).

  python build/sample_check.py [--per-driver 12]

For each speaker it picks clips that are new since wave 1, half of them lines that carry performance tags (a spoken tag is the
defect that is hard to see any other way), the rest at random. It runs check_audio.py on them and summarises.
"""
import argparse
import json
import random
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--per-driver", type=int, default=12)
    ap.add_argument("--seed", type=int, default=11)
    args = ap.parse_args()
    rng = random.Random(args.seed)
    data = json.loads((ROOT / "lines.json").read_text(encoding="utf-8"))
    rows = [r for r in data["lines"] if r["stage"] != "1" and (ROOT / r["file"]).exists()]
    picked = []
    for sp in data["cast"]:
        mine = [r for r in rows if r["speaker"] == sp]
        tagged = [r for r in mine if "[" in r["text"]]
        plain = [r for r in mine if "[" not in r["text"]]
        half = args.per_driver // 2
        chosen = rng.sample(tagged, min(half, len(tagged)))
        chosen += rng.sample(plain, min(args.per_driver - len(chosen), len(plain)))
        picked += [r["id"] for r in chosen]
    (ROOT / "_checks").mkdir(exist_ok=True)
    (ROOT / "_checks" / "sample_ids.txt").write_text("\n".join(picked), encoding="utf-8")
    print(f"sampling {len(picked)} clips ({sum(1 for i in picked if '[' in next(r['text'] for r in rows if r['id'] == i))} with tags)")
    subprocess.run([sys.executable, "-I", str(HERE / "check_audio.py"), "--only", *picked], check=True, stdout=subprocess.DEVNULL)
    rep = json.loads((ROOT / "_checks" / "report.json").read_text(encoding="utf-8"))
    (ROOT / "_checks" / "report_sample.json").write_text(json.dumps(rep, indent=1), encoding="utf-8")
    flagged = {k: v for k, v in rep.items() if v["flags"]}
    tagbad = {k: v for k, v in flagged.items() if any(f.startswith("TAG SPOKEN") for f in v["flags"])}
    recall = [v["word_recall"] for v in rep.values() if "word_recall" in v]
    print(f"checked {len(rep)} | mean word recall {sum(recall) / len(recall):.3f} | flagged {len(flagged)} | tag spoken aloud in {len(tagbad)}")
    rows_by_id = {r["id"]: r for r in rows}
    for k, v in flagged.items():
        print(f"  {k:36} {v['flags']} | wanted: {rows_by_id[k]['subtitle_text']!r} | heard: {v.get('heard', '')!r}")


if __name__ == "__main__":
    main()
