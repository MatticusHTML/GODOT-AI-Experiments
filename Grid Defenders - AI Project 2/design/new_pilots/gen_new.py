"""Portraits, ship pictures and voice lines for the 8 idea pilots. Each call is made once; done files are skipped.
   gen_new.py images | voices     Keys are read at run time (tools/keys.py) and never written anywhere."""
import base64,io,json,sys,time,urllib.request,urllib.error
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
T=Path(r"C:/Users/matti/OneDrive/Documents/GodotProjects - AI/Grid Defenders - AI Project 2/tools")
sys.path.insert(0,str(T)); sys.dont_write_bytecode=True
import gen_images as G, make_chatter as M
from PIL import Image
from new_pilots import new
W=Path(__file__).parent; LOG=W/"spend_log.txt"
def log(s):
    print(s,flush=True)
    with LOG.open("a",encoding="utf8") as f: f.write(time.strftime("%Y-%m-%dT%H:%M:%S ")+s+"\n")
M.FX.update({
 "collar":"highpass=f=180,lowpass=f=6500,acrusher=bits=11:mix=0.12,aecho=0.8:0.35:9:0.3",
 "headset":"highpass=f=140,lowpass=f=8500",
 "colony":"aresample=44100,asplit=3[a][b][c];[b]asetrate=44100*0.94,aresample=44100,atempo=1.0638,adelay=28[l];[c]asetrate=44100*1.09,aresample=44100,atempo=0.9174,adelay=46[h];[a][l][h]amix=inputs=3:weights='0.8 0.45 0.4':normalize=0,chorus=0.6:0.8:35|52:0.3|0.25:0.3|0.45:2|2.6",
 "typo":"asplit[d][w];[w]afftfilt=real='hypot(re,im)*cos(0)':imag='hypot(re,im)*sin(0)':win_size=256:overlap=0.75,volume=0.8[r];[d][r]amix=inputs=2:weights='0.85 0.35':normalize=0,aecho=0.8:0.4:22:0.2"})
def image(j):
    name,prompt,size,out,target=j
    raw=W/"raw"/(out.stem+("_ship" if name.startswith("ship") else "_portrait")+".png")
    if raw.exists(): return
    body=json.dumps(dict(model="gpt-image-2.6-sunburst",prompt=prompt,size=size,quality="medium",n=1)).encode()
    req=urllib.request.Request("https://api.openai.com/v1/images/generations",data=body,headers={"Authorization":"Bearer "+key,"Content-Type":"application/json"})
    try: d=json.load(urllib.request.urlopen(req,timeout=300))
    except urllib.error.HTTPError as e: return log(f"FAIL {name} HTTP {e.code} {e.read()[:200]!r}")
    raw.parent.mkdir(exist_ok=True); raw.write_bytes(base64.b64decode(d["data"][0]["b64_json"]))
    out.parent.mkdir(parents=True,exist_ok=True)
    Image.open(raw).convert("RGB").resize(target,Image.LANCZOS).save(out,"WEBP",quality=87,method=6)
    u=d.get("usage",{}); log(f"image {name} medium {size} in={u.get('input_tokens')} out={u.get('output_tokens')}")
def voice(r):
    id,n,text,v,fx=r; raw=W/"raw"/f"{id}_{n}.mp3"
    if not raw.exists():
        try: a,b=M.speak(v,text)
        except urllib.error.HTTPError as e: return log(f"FAIL voice {id}_{n} HTTP {e.code} {e.read()[:200]!r}")
        raw.parent.mkdir(exist_ok=True); raw.write_bytes(a); log(f"voice {id}_{n} eleven_v4 chars={len(text)} billed={b}")
    M.ship(raw,W/"voices"/f"{id}_{n}.ogg",fx)
if sys.argv[1]=="images":
    key=G.get_key("openai"); js=[]
    for c in new:
        js.append(("portrait:"+c["id"],G.PORTRAIT_STYLE+c["portrait"]+". Accent color "+c["color"]+".","1024x1024",W/"portraits"/f"{c['id']}.webp",(512,512)))
        js.append(("ship:"+c["id"],G.SHIP_STYLE+c["ship"]["prompt"]+".","1536x1024",W/"ships"/f"{c['id']}.webp",(768,512)))
    with ThreadPoolExecutor(6) as p: list(p.map(image,js))
else:
    with ThreadPoolExecutor(3) as p: list(p.map(voice,[(c["id"],i+1,l,c["voice"]["id"],c["voice"].get("fx","")) for c in new for i,l in enumerate(c["lines"])]))
