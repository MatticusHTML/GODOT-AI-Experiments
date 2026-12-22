"""Joins the per-run city_*.json files into city.json (buildings.py can be run in parts, side by side)."""
import glob, json, os, sys
d = sys.argv[1]
main = os.path.join(d, "city.json")
m = json.load(open(main)) if os.path.exists(main) else {}
for f in sorted(glob.glob(os.path.join(d, "city_*.json")), key=os.path.getmtime):
    m.update(json.load(open(f)))
json.dump(m, open(main, "w"))
print(len(m), "models", {k: [round(x) for x in v["size"]] + [len(v["chunks"])] for k, v in m.items()})
