from pathlib import Path
import argparse
import json
from functools import lru_cache
from PIL import Image,ImageDraw,ImageFont
parser=argparse.ArgumentParser(description="将九组同机位全貌图排成对照图卡及总览")
parser.add_argument("root",type=Path,help="包含模型目录的路径")
parser.add_argument("--sans",required=True,help="中文无衬线字体文件")
parser.add_argument("--serif",required=True,help="中文衬线字体文件")
args=parser.parse_args()
root=args.root.resolve()
(root/"对照").mkdir(exist_ok=True)
sites=json.loads(Path(__file__).with_name("地标时期.json").read_text(encoding="utf-8"))
@lru_cache
def font(size,serif=False):
    return ImageFont.truetype(args.serif if serif else args.sans,size)
paper='#f7f4eb';ink='#253d34';muted='#526457';hair='#c3c5b7';brown='#83562e'
def label(d,x,y,t,size,color=ink,serif=False):
    d.text((x,y),t,font=font(size,serif),fill=color,anchor='lt')
def wrap(d,txt,size,width):
    lines=['']
    for ch in txt:
        if lines[-1] and d.textlength(lines[-1]+ch,font=font(size))>width and ch not in '。，、）':
            lines.append('')
        lines[-1]+=ch
    return lines
def put_img(bg,path,x,y,w,h):
    with Image.open(path) as pic:
        bg.paste(pic.convert('RGB').resize((w,h),Image.Resampling.LANCZOS),(x,y))
def line(d,x,y,end):
    d.line((x,y,end,y),fill=hair,width=2)
# Three rows, each with three independent same-view pairs.
W=3016
atlas=Image.new('RGB',(W,1985),paper);ad=ImageDraw.Draw(atlas)
label(ad,48,40,'青山村地标 · 发展前后',76,serif=True)
label(ad,50,152,'九处原址的建筑与土地使用变化',35,muted)
label(ad,2317,157,'左为发展前　／　右为发展后',29,muted)
line(ad,48,216,W-48)
for i,s in enumerate(sites):
    n=s['name'];directory=root/'模型'/n;b=directory/'发展前全貌.jpg';a=directory/'模型全貌.jpg'
    plate=Image.new('RGB',(2208,1146),paper);d=ImageDraw.Draw(plate)
    label(d,46,34,'青山村地标  /  发展前后',26,muted)
    label(d,44,93,n,74,serif=True)
    label(d,1598,122,s['time'],34)
    line(d,46,196,2162)
    for side,(im,phase,key) in enumerate([(b,'发展前','before'),(a,'发展后','after')]):
        x=46+side*1070
        label(d,x,220,phase,28,brown if side==0 else muted)
        label(d,x+116,216,s[key],34)
        put_img(plate,im,x,282,1045,653)
    label(d,46,973,s['reading'],30)
    label(d,46,1044,'复原依据',24,brown)
    label(d,180,1044,s['limit'],25,muted)
    assert d.textlength(s['reading'],font=font(30))<=2116
    assert d.textlength(s['limit'],font=font(25))<=1970
    out=root/'对照'/(n+'.jpg');plate.save(out,quality=93,subsampling=0,optimize=True)
    x=48+(i%3)*982;y=261+(i//3)*558
    label(ad,x,y,n,51,serif=True)
    label(ad,x,y+87,'发展前',26,brown);label(ad,x+481,y+87,'发展后',26,muted)
    put_img(atlas,b,x,y+133,466,291)
    put_img(atlas,a,x+481,y+133,466,291)
    for j,t in enumerate(wrap(ad,s['before'],25,466)):label(ad,x,y+454+j*31,t,25)
    for j,t in enumerate(wrap(ad,s['after'],25,466)):label(ad,x+481,y+454+j*31,t,25)
    line(ad,x,y+529,x+947)
label(ad,49,1940,'片中建筑与植被为三维复原。旧貌的照片、文字依据及推定细节见各地点对照图与设计索引。',24,muted)
atlas.save(root/'新旧对照总览.jpg',quality=93,subsampling=0,optimize=True)
