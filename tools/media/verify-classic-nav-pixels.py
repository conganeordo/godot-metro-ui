from pathlib import Path
from PIL import Image
from statistics import median
import json, re
root=Path(__file__).resolve().parents[2]
v=root/"validation"
def read(name):
    return Image.open(v/f"classic-nav-{name}.png").convert("RGB")
ref=read("start-rest")
target=ref.getpixel((435,172))
def edge(img):
    px=img.load(); profile=[]
    for x in range(2,img.width-2,2):
        for y in range(12,min(660,img.height-60)):
            if max(abs(u-w) for u,w in zip(px[x,y],target))<=3:
                profile.append((x,y));break
    if len(profile)<18:
        raise RuntimeError(f"only {len(profile)} real tile edge columns for {target}")
    n=max(3,len(profile)//10)
    return {"samples":len(profile),"span":profile[-1][0]-profile[0][0],
            "top_left":median(p[1] for p in profile[:n]),"top_right":median(p[1] for p in profile[-n:])}
checks={}
for name in ["start-rest","basic-first-out","basic-pointer-in","tile-weather-out","tile-photos-back-in"]:
    d=edge(read(name));d["tilt_delta_px"]=d["top_right"]-d["top_left"];checks[name]=d
log=(v/"metro-classic-nav-live.log").read_text(encoding="utf-8",errors="replace")
p={}
for n,d in re.findall(r"METRO_CLASSIC_NAV_GEOMETRY ([\w-]+) (\{[^\r\n]+\})",log):
    p[n]=json.loads(d)
want=["basic-first-out","basic-first-in","basic-pointer-out","basic-pointer-in","basic-escape-out","basic-escape-in","feather-pointer-back-out","feather-pointer-back-in","feather-escape-back-out","feather-escape-back-in"]
ok=abs(checks["start-rest"]["tilt_delta_px"])<=1
ok=ok and all(abs(checks[n]["tilt_delta_px"])>=4 for n in checks if n!="start-rest")
ok=ok and all(n in p and p[n]["shader"] for n in want)
ok=ok and len({v["hinge"] for k,v in p.items() if v["kind"] in ["basic","feather"]})==1
e={"color":target,"edge_samples":checks,"true_projector_samples":len(p),"hinges":sorted({v["hinge"] for v in p.values()}),"verified":ok}
(v/"metro-classic-nav-pixel-checks.json").write_text(json.dumps(e,indent=2),encoding="utf-8")
print(json.dumps(e,ensure_ascii=False))
raise SystemExit(0 if ok else 3)
