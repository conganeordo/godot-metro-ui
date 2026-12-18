from pathlib import Path
import json, sys
from PIL import Image, ImageDraw

root=Path(__file__).resolve().parents[2]/"validation"
names=["v2-01-phone-before-tap","v2-02-shell-only-mail",
       "v2-03-shell-mail-flips","v2-04-mail-settled",
       "v2-05-return-mail-first","v2-06-return-settled",
       "v2-07-live-tilt","v2-08-live-back","v2-09-feather-mail-list"]
pics=[Image.open(root/(n+".png")).convert("RGB") for n in names]
trace=json.loads((root/"wp7-phase-trace.json").read_text(encoding="utf-8"))
checks=[]

def check(label, good, result):
    checks.append(dict(check=label,pass_=bool(good),observed=result))

def teal(im,x,y):
    r,g,b=im.getpixel((x,y))
    return r<=12 and 105<=g<=130 and 119<=b<=141

def pixels(im,x0,y0,x1,y1):
    return sum(teal(im,x,y) for y in range(y0,y1) for x in range(x0,x1))

# These coordinates are stable in 1140x760, fixed-fps, default-accent capture.
regions=[(361,96,563,298),(569,96,771,298),(361,304,771,506)]
counts=[[pixels(im,*region) for region in regions] for im in pics]
before,held,turn,mail,returned,settled,live,back,feather=counts
check("Start has three adjacent flat tiles",min(before)>25000,before)
check("Only selected Mail survives the hold",held[0]>.9*before[0] and max(held[1:])<80,held)
check("Selected Mail folds as other tiles stay absent",1800<turn[0]<.97*held[0] and max(turn[1:])<80,turn)
check("Returning Mail appears before neighboring tiles",returned[0]>1500 and max(returned[1:])<80,returned)
check("Return restores neighboring tiles",min(settled)>25000,settled)
rows=[pixels(pics[6],361,y,563,y+1) for y in (124,156,219,258)]
check("Live Tile in-flight face is perspective-projected, not uniformly squashed",max(rows)-min(rows)>=9,rows)
check("Animated face changes from its pre-roll screenshot",pics[7].crop(regions[0]).tobytes()!=pics[5].crop(regions[0]).tobytes(),back[0])
order=[(i["motion"],i["in"],i["back"]) for i in trace]
expected=[("shell",False,False),("basic",True,False),
          ("feather",False,False),("feather",True,False),
          ("feather",False,True),("feather",True,True),
          ("basic",False,True),("shell",True,True)]
check("Shell, Basic and Feather route in the expected order",order==expected,order)
frames=[i["frame"] for i in trace]
diff=[b-a for a,b in zip(frames,frames[1:])]
check("Whole app enters in about 15 frames; reverse exit in about 10",len(diff)==7 and abs(diff[1]-15)<=2 and abs(diff[-1]-10)<=2,diff)
result=dict(test_canvases=9,capture_fps=30,image_checks=checks,failures=sum(not c["pass_"] for c in checks))
(root/"wp7-motion-checks.json").write_text(json.dumps(result,indent=2),encoding="utf-8")
labels=["Start, before tap","Only Mail remains","Selected Mail flips","Mail, settled",
        "Back: Mail returns first","Start is restored","Perspective Live Tile in-flight",
        "Live Tile back face","Feather: rows leave in order"]
sheet=Image.new("RGB",(1440,1011),(15,24,33))
draw=ImageDraw.Draw(sheet)
draw.text((16,10),"WP7 motion pass  |  Godot 4.8, real viewport frames  |  30 fps",
          fill=(235,244,246),font_size=20)
for j,(im,label) in enumerate(zip(pics,labels)):
    x=10+j%3*476
    y=45+j//3*318
    sheet.paste(im.resize((465,310),Image.Resampling.LANCZOS),(x,y))
    draw.rectangle((x+8,y+7,x+460,y+29),fill=(15,24,33))
    draw.text((x+13,y+8),f"{j+1:02d}   {label}",fill=(242,248,249),font_size=15)
sheet.save(root/"wp7-motion-v2-frames.png")
print(json.dumps(result,indent=2))
sys.exit(bool(result["failures"]))
