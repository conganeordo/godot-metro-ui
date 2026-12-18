from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageChops
import json, sys
root=Path(__file__).resolve().parents[2]
v=root/"validation"
trace=json.loads((v/"v3-timing.json").read_text(encoding="utf8"))
def snap(n):
    return Image.open(v/(n+".png")).convert("RGB")
def changed(image1,image2,box):
    a=snap(image1).crop(box)
    b=snap(image2).crop(box)
    return sum(max(px)>18 for px in ImageChops.difference(a,b).getdata())
def get(name,after=-1):
    return next(x["frame"] for x in trace if x["event"]==name and x["frame"]>=after)
d=get("desktop_release")
p=get("phone_release")
metrics={}
def check(k,value,passes):
    metrics[k]={"observed":value,"pass":bool(passes)}
n=get("desktop_flight_false_false",d)-d
check("desktop dispatch, frames after release",n,n==0)
n=get("shell_false_false",p)-p
check("phone dispatch, frames after release",n,n==0)
n=get("desktop_settled",d)-d
check("desktop settles in fixed 60 fps recording, frames",n,23<=n<=30)
n=get("phone_settled",p)-p
check("phone settles in fixed 60 fps recording, frames",n,35<=n<=50)
n=changed("v3-01-start-zh","v3-02-desktop-press",(66,320,210,475))
check("desktop mail visibly responds before release, changed pixels",n,n>450)
n=changed("v3-01-start-zh","v3-03-desktop-early-flight",(66,320,210,475))
check("desktop mail region changes during first flight sample, changed pixels",n,n>2500)
n=changed("v3-06-phone-zh","v3-07-phone-early",(390,97,562,270))
check("phone mail top-left tile moves in early sample, changed pixels",n,n>1900)
n=changed("v3-06-phone-zh","v3-07-phone-early",(570,97,742,270))
check("same early frame leaves neighboring calendar mostly flat",n,n<4500)
for key in ["v3-11-compact-zh","v3-12-compact-catalog-zh"]:
    sz=snap(key).size
    check(key,sz,sz==(420,760))
font_path=root/"addons"/"metro"/"fonts"/"NotoSansSC-Variable.ttf"
def font(n):
    f=ImageFont.truetype(str(font_path),n)
    try:f.set_variation_by_axes([430])
    except OSError:pass
    return f
out=Image.new("RGB",(1440,1018),(10,20,27))
draw=ImageDraw.Draw(out)
draw.text((17,11),"Metro · 中文版与动效实机截图",font=font(21),fill="#ffffff")
tiles=[
    ("before-v3-01-start","01  上一版 · 桌面开始屏"),
    ("v3-01-start-zh","02  新版 · 桌面开始屏"),
    ("v3-05-mail-zh","03  新版 · 邮件"),
    ("v3-02-desktop-press","04  桌面 · 松手前"),
    ("v3-03-desktop-early-flight","05  桌面 · 翻开的第一段"),
    ("v3-04-desktop-back-face","06  桌面 · 邮件画面接管"),
    ("v3-07-phone-early","07  手机 · 邮件先动"),
    ("v3-12-compact-catalog-zh","08  窄屏 · 中文样式库"),
    ("v3-11-compact-zh","09  窄屏 · 中文开始屏")]
for j,(key,label) in enumerate(tiles):
    x=10+j%3*477
    y=45+j//3*324
    draw.text((x+3,y),label,font=font(16),fill="#eef7fa")
    im=snap(key)
    im.thumbnail((464,297))
    out.paste(im,(x+(464-im.width)//2,y+24))
out.save(v/"metro-v3-zh-compare.png")
result={"fps":60,"checks":metrics,"failures":sum(not t["pass"] for t in metrics.values())}
(v/"metro-v3-zh-checks.json").write_text(json.dumps(result,indent=2),encoding="utf8")
print(json.dumps(result,indent=2))
sys.exit(bool(result["failures"]))
