from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import json, sys
root=Path(__file__).resolve().parents[2]
folder=root/"validation"
def take(phase,frame):
    return Image.open(folder/f"flip-qa-{phase}-{frame}.png").convert("RGB")
before=take("before","09")
after=take("after","09")
rest=take("after","rest")
settled=take("after","settled")
fixtures=[
    ("small", (65,166,177,278), (30,158,217,284), (42,107,224), (183,168,216,276)),
    ("medium", (286,162,479,355), (220,155,539,358), (0,152,118), (485,164,518,351)),
    ("wide", (605,162,930,354), (547,155,981,356), (194,85,40), (936,164,969,351)),
]
def points(im,probe,color):
    x0,y0,x1,y1=probe
    img=im.load()
    return [(x,y) for y in range(y0,y1) for x in range(x0,x1)
            if max(abs(img[x,y][i]-color[i]) for i in range(3))<=14]
def ext(pts,box):
    l,t,r,b=box
    return sum(x<l or x>=r or y<t or y>=b for x,y in pts)
checks={}
def check(name,passed,observed):
    checks[name]={"pass":bool(passed),"observed":observed}
for name,box,probe,color,neighbor in fixtures:
    old=ext(points(before,probe,color),box)
    over=ext(points(after,probe,color),box)
    a=ext(points(rest,probe,color),box)
    b=ext(points(settled,probe,color),box)
    overlap=len(points(after,neighbor,color))
    check(name+" plane extends outside resting bounds only in flight",old==0 and over>120 and a==b==0,[old,over,a,b])
    check(name+" draws above neighboring swatch",overlap>15,overlap)
    p=points(after,probe,color)
    ranges={}
    for x,y in p:
        if y not in ranges:ranges[y]=[x,x]
        else:ranges[y]=[min(x,ranges[y][0]),max(x,ranges[y][1])]
    ys=sorted(ranges)
    aa,cc=ys[len(ys)//5],ys[len(ys)*4//5]
    bb=(aa+cc)//2
    curvature=abs(ranges[bb][0]-(ranges[aa][0]+(ranges[cc][0]-ranges[aa][0])*(bb-aa)/(cc-aa)))
    check(name+" left edge is a straight projected line",curvature<2.5,round(curvature,2))
wine=points(after,(801,400,1140,599),(172,73,124))
outside=sum(x>=1093 or y<412 or y>=586 for x,y in wine)
check("scroll container clips overflow at its boundary",len(wine)>400 and outside==0,[len(wine),outside])
result={"tests":checks,"failures":sum(not v["pass"] for v in checks.values())}
(folder/"flip-qa-results.json").write_text(json.dumps(result,indent=2),encoding="utf-8")
font=ImageFont.truetype(str(root/"addons"/"metro"/"fonts"/"NotoSansSC-Variable.ttf"),26)
small=ImageFont.truetype(str(root/"addons"/"metro"/"fonts"/"NotoSansSC-Variable.ttf"),19)
for f in [font,small]:
    try:f.set_variation_by_axes([430])
    except OSError:pass
sheet=Image.new("RGB",(2280,825),(12,25,34))
d=ImageDraw.Draw(sheet)
d.text((48,12),"修复前  ·  同一时刻的无损原帧",font=font,fill="#f2faf9")
d.text((1188,12),"修复后  ·  透视不裁切，文字按目标尺寸绘制",font=font,fill="#f2faf9")
sheet.paste(before,(0,48))
sheet.paste(after,(1140,48))
d.line((1139,44,1139,819),fill="#647585",width=2)
sheet.save(folder/"metro-flip-before-after.png")
print(json.dumps(result,indent=2))
sys.exit(bool(result["failures"]))
