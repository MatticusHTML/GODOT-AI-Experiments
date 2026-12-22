"""Paints Byte's portrait from the 3D model (python design/byte/gen.py <n>). The key is read at run time (tools/keys.py)."""
import base64, json, sys, time, urllib.request, urllib.error
from pathlib import Path
sys.dont_write_bytecode = True
H = Path(__file__).resolve().parent
sys.path.insert(0, str(H.parents[1] / "tools"))
from keys import get_key  # noqa: E402
B = b"xxBYTExx"
body = b""
for k, v in {"model": "gpt-image-2.6-sunburst", "prompt": (H / "portrait.txt").read_text(encoding="utf-8"), "size": "1024x1024", "quality": "high", "n": "1"}.items():
    body += b"--" + B + f'\r\nContent-Disposition: form-data; name="{k}"\r\n\r\n{v}\r\n'.encode()
for f in ("ref_3d_byte.png", "ref_old_portrait.png"):
    body += b"--" + B + f'\r\nContent-Disposition: form-data; name="image[]"; filename="{f}"\r\nContent-Type: image/png\r\n\r\n'.encode() + (H / f).read_bytes() + b"\r\n"
body += b"--" + B + b"--\r\n"
r = urllib.request.Request("https://api.openai.com/v1/images/edits", data=body, headers={"Authorization": "Bearer " + get_key("openai"), "Content-Type": "multipart/form-data; boundary=" + B.decode()})
try:
    d = json.load(urllib.request.urlopen(r, timeout=400))
except urllib.error.HTTPError as e:
    sys.exit(f"HTTP {e.code} {e.read()[:400]!r}")
out = H / f"portrait_{sys.argv[1]}.png"
out.write_bytes(base64.b64decode(d["data"][0]["b64_json"]))
line = f"{time.strftime('%Y-%m-%dT%H:%M:%S')} | portrait_{sys.argv[1]} | gpt-image-2.6-sunburst high 1024 edit | {json.dumps(d.get('usage', {}))}"
(H / "spend_log.txt").open("a", encoding="utf-8").write(line + "\n")
print(line)
