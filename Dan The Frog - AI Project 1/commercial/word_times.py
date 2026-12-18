"""Asks speech-to-text when each word of each voice clip is spoken, so pictures can be timed to words.
Writes commercial/words.json. Skips clips already listed."""
import json
import sys
import urllib.request
import uuid
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
from keys import get_key  # noqa: E402

HERE = Path(__file__).resolve().parent
COMMERCIAL = Path(__file__).resolve().parents[2] / "Commercial"   # the one place this folder is spelled out
assert COMMERCIAL.is_dir(), f"Commercial folder not found at {COMMERCIAL}"   # never create a mistyped sibling folder
CLIPS = COMMERCIAL / "voice_clips"
script = json.loads((HERE / "script.json").read_text(encoding="utf-8"))
path = HERE / "words.json"
words = json.loads(path.read_text()) if path.exists() else {}
for line in script["lines"]:
    if line["id"] in words:
        continue
    b = uuid.uuid4().hex
    audio = (CLIPS / f"{line['id']}_{line['who']}.wav").read_bytes()
    body = ('--%s\r\nContent-Disposition: form-data; name="model_id"\r\n\r\nscribe_v1\r\n--%s\r\nContent-Disposition: form-data; name="tag_audio_events"\r\n\r\nfalse\r\n--%s\r\nContent-Disposition: form-data; name="file"; filename="a.wav"\r\nContent-Type: audio/wav\r\n\r\n' % (b, b, b)).encode() + audio + ('\r\n--%s--\r\n' % b).encode()
    req = urllib.request.Request("https://api.elevenlabs.io/v1/speech-to-text", data=body,
                                 headers={"xi-api-key": get_key("elevenlabs"), "Content-Type": "multipart/form-data; boundary=" + b})
    got = json.load(urllib.request.urlopen(req, timeout=90))
    words[line["id"]] = [[w["text"], round(w["start"], 2), round(w["end"], 2)] for w in got.get("words", []) if w.get("type") == "word"]
path.write_text(json.dumps(words), encoding="utf-8")
for k, v in words.items():
    print(k, " ".join(f"{w}@{s:.1f}" for w, s, e in v))
