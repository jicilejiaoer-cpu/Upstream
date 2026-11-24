"""Print the 2014 field edition of the original ink atlas and the worn notebook cloth."""
import argparse
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageOps
from scipy.ndimage import gaussian_filter

ROOT = Path(__file__).resolve().parents[3]
GAME = ROOT / "game"
OUT = ROOT / "build/field_desk"
ATLAS = ROOT / "demos/qingshan-guide/游戏底图"
SITES = json.loads((GAME / "data/old_sites.json").read_text())["sites"]
COPY = json.loads((GAME / "data/field_desk.json").read_text())
# Label offsets in the printed inset keep neighbouring Dongwu buildings legible.
PINS = {"market": (.17,.72), "school": (.38,.79), "hall": (.23,.48),
        "library": (.46,.60), "visitor": (.43,.37), "nature": (.61,.49), "lake": (.79,.39)}
W, H = 2230, 1620
BORDER = (75, 249, 2155, 1399)
rng = np.random.default_rng(1973)


def noise(w, h, spacing):
    small = rng.integers(0, 256, (max(2,h//spacing), max(2,w//spacing)), dtype=np.uint8)
    return np.asarray(Image.fromarray(small).resize((w,h), Image.Resampling.BICUBIC)).astype('f')/255-.5


def lettering(draw, xy, string, font, size, color, anchor="mm", tracking=0):
    f = ImageFont.truetype(str(font), size)
    if not tracking:
        draw.text(xy,string,font=f,fill=color,anchor=anchor)
        return
    lengths = [draw.textlength(c,font=f) for c in string]
    total = sum(lengths) + tracking * (len(string)-1)
    x = xy[0] - total/2
    for char, length in zip(string,lengths):
        draw.text((x,xy[1]),char,font=f,fill=color,anchor="lm")
        x += length+tracking


def drawing(source):
    im = Image.open(source).convert("RGBA")
    mask = im.getchannel("A")
    im = im.crop(mask.getbbox())
    base = Image.new("RGB",im.size,"white")
    base.paste(im.convert("RGB"),mask=im.getchannel("A"))
    gray = np.asarray(ImageOps.grayscale(base)).astype('f') / 255
    soft = gaussian_filter(gray,1.6)
    broad = gaussian_filter(gray,9.0)
    yy, xx = np.indices(gray.shape)
    strokes = np.maximum(broad-gray,0)*2.7 + np.maximum(soft-gray,0)*2.5
    hatch = (.5+.5*np.sin(xx*.94+yy*.66)) * np.maximum(.85-gray,0)*.63
    ink = np.clip(strokes+hatch+(1-gray)*.46, 0, 1)
    rgba = np.zeros((*gray.shape,4),np.uint8)
    rgba[:,:,:3] = (56,56,43)
    rgba[:,:,3] = np.uint8(ink*255)
    return Image.fromarray(rgba)


def location_marks():
    records=json.loads((ATLAS/"地标与游线.geojson").read_text())["features"]
    uv={f["properties"]["name"]:f["properties"]["base_uv"] for f in records if f.get("properties") and "base_uv" in f["properties"] and f["properties"]["base_uv"]}
    known={"library":uv["融设计图书馆"],"school":None,"nature":uv["青山自然学校"],"market":uv["塔边市场"],"lake":uv["龙坞水库"]}
    # Three matching buildings register the game-space metres to the original ink
    # sheet. The surveyed lake uses the original atlas anchor on its bank.
    match=[s for s in SITES if s["id"] in ("market","library","nature")]
    basis=np.array([[s["origin"][0],s["origin"][2],1] for s in match])
    transform=np.linalg.solve(basis,np.array([known[s["id"]] for s in match]))
    return {s["id"]:known.get(s["id"]) or np.array([s["origin"][0],s["origin"][2],1])@transform for s in SITES}


def map_print(font, roman):
    yy,xx=np.indices((H,W),dtype='f')
    paper=np.array([224,213,184],dtype='f') + (noise(W,H,176)*14+noise(W,H,13)*4+rng.normal(0,1.6,(H,W)))[:,:,None]
    img=Image.fromarray(paper.clip(0,255).astype("uint8"))
    left,top,right,bottom=BORDER
    # Keep the very same valley brushwork as the travel atlas. Only markings change era.
    original=Image.open(ATLAS/"ink.png").convert("L").resize((right-left,bottom-top),Image.Resampling.LANCZOS)
    strength=np.clip((236-np.asarray(original).astype('f'))/204,0,1)*.81
    art=paper[top:bottom,left:right]*(1-strength[:,:,None])+np.array([54,61,49])*strength[:,:,None]
    img.paste(Image.fromarray(art.astype('uint8')),(left,top))
    d=ImageDraw.Draw(img)
    locations=location_marks()
    d.rectangle(BORDER,outline=(105,109,89),width=3)
    d.rectangle((68,242,2162,1406),outline=(156,151,122),width=1)
    for i in range(51):
        x=75+i*(2155-75)/50; tick=15 if i%5==0 else 6
        d.line((x,249,x,249+tick),fill=(119,121,94),width=2)
        d.line((x,1399,x,1399-tick),fill=(119,121,94),width=2)
    lettering(d,(225,134),"青山村走访图",font,85,(58,64,51),"lm",0)
    lettering(d,(228,52),"浙江余杭　黄湖镇",font,27,(110,109,86),"lm")
    lettering(d,(2150,120),"二〇一四年冬末",font,45,(97,85,65),"rm")
    d.line((1660,168,2150,168),fill=(143,126,96),width=2)
    cx,cy=2040,409
    d.ellipse((cx-29,cy-29,cx+29,cy+29),outline=(119,121,95),width=2)
    d.polygon([(cx,cy-56),(cx-12,cy+20),(cx,cy+8)],fill=(71,83,69))
    d.line([(cx,cy-56),(cx+12,cy+20),(cx,cy+8)],fill=(71,83,69),width=2)
    lettering(d,(cx,cy-77),"北",font,30,(78,83,68))
    # Different engraved silhouettes are printed on the sheet at all seven sites.
    for site in SITES:
        sx,sy=(PINS[site['id']][0]*W,PINS[site['id']][1]*H)
        u,v=locations[site["id"]]
        anchor=(left+u*(right-left),top+v*(bottom-top))
        d.line([anchor,((sx+anchor[0])/2,anchor[1]),(sx,sy+19)],fill=(130,91,66),width=3)
        x,y=anchor
        d.ellipse((x-6,y-6,x+6,y+6),fill=(147,69,44),outline=(225,212,178),width=2)
        stamp=drawing(OUT/(site["id"]+".png"))
        stamp.thumbnail((258,130),Image.Resampling.LANCZOS)
        pos=(int(sx-stamp.width/2),int(sy-stamp.height+9))
        mask=stamp.getchannel("A").filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(3))
        img.paste((224,213,183),(*pos,pos[0]+stamp.width,pos[1]+stamp.height),mask)
        img.paste(stamp,pos,stamp)
    # River lettering and scale belong to the map legend, not the interface.
    lettering(d,(102,1508),"旧址",font,32,(90,89,69),"lm")
    d.ellipse((71,1501,84,1514),fill=(147,69,44))
    lettering(d,(435,1508),"村道",font,32,(90,89,69),"lm")
    d.line((355,1509,419,1509),fill=(135,127,106),width=4)
    d.line((698,1509,755,1509),fill=(110,140,125),width=8)
    lettering(d,(776,1508),"库岸",font,32,(90,89,69),"lm")
    length=(right-left)*.1  # Original ink sheet represents five kilometres across.
    d.line((2145-length,1518,2145,1518),fill=(81,87,72),width=3)
    for i in range(3):
        x=2145-length+i*length/2;d.line((x,1518,x,1505),fill=(81,87,72),width=3)
    lettering(d,(2145,1480),"500 米",font,24,(83,88,71),"rm")
    # Creases bleach the ink on their summit; foxing collects towards the edges.
    data=np.asarray(img).astype('f')
    for pos,axv in [(W*.333,xx),(W*.665,xx),(H*.52,yy)]:
        q=axv-pos+np.sin((yy if axv is xx else xx)*.012)*1.5
        data+= (np.exp(-q*q/30)*15-np.exp(-(q-5)**2/24)*9)[:,:,None]
    edge=np.minimum.reduce([xx,W-1-xx,yy,H-1-yy])
    data-=np.exp(-edge/28)[:,:,None]*np.array([19,24,27])
    # An incomplete dry tea ring at the lower-right, clear of place names.
    r=np.hypot((xx-W*.92)*.93,(yy-H*.82)*1.07)
    mark=np.exp(-((r-141-noise(W,H,40)*3)/4)**2)*np.clip(.60+noise(W,H,100),0,1)
    data-=mark[:,:,None]*np.array([34,44,50])
    for i in range(1900):
        x=int(rng.integers(W)); y=int(rng.integers(H))
        if min(x,W-x,y,H-y)>110 and i%12: continue
        radius=int(rng.integers(1,4));data[max(0,y-radius):y+radius,max(0,x-radius):x+radius]-=rng.uniform(3,20)
    # Thumb-worn fold intersections, broken tea arcs, and a rubbed lower corner.
    for fx,fy in [(W*.333,H*.52),(W*.665,H*.52),(W*.665,H*.083)]:
        dist=np.hypot((xx-fx)*.8,(yy-fy)*1.4)
        data+=np.exp(-dist/21)[:,:,None]*np.array([15,13,9])
    fold_band=np.exp(-((xx-W*.665)/6)**2)*np.clip(noise(W,H,14)+.15,0,1)
    data-=fold_band[:,:,None]*np.array([29,32,36])
    grime=np.exp(-np.hypot((W-xx)*.48,(H-yy)*.79)/103)*(.7+noise(W,H,29))
    data-=grime[:,:,None]*np.array([38,48,61])
    survey = Image.fromarray(np.uint8(data.clip(0,255)))
    survey.save(OUT/"map.jpg", quality=94, subsampling=0)
    # Book leaves and the fullscreen survey share the same print. The small
    # blank header sample extends the paper beneath the controls and side margins.
    panorama = GAME/"assets/field_desk/panorama"
    panorama.mkdir(parents=True, exist_ok=True)
    with Image.open(OUT/"map.jpg") as printed:
        printed.save(panorama/"field_survey.webp", quality=94, method=6)
        fibers = printed.crop((930, 40, 1330, 156))
        # Remove the original page's broad lighting gradient and mirror the edges
        # so the small stock sample tiles without bands on tall displays.
        sample = np.asarray(fibers, dtype="float32")
        smooth = np.asarray(fibers.filter(ImageFilter.GaussianBlur(16)), dtype="float32")
        fibers = Image.fromarray(np.uint8(np.clip(sample.mean(axis=(0, 1)) + 0.8 * (sample - smooth), 0, 255)))
        strip = Image.new("RGB", (fibers.width * 2, fibers.height))
        strip.paste(fibers)
        strip.paste(ImageOps.mirror(fibers), (fibers.width, 0))
        stock = Image.new("RGB", (strip.width, strip.height * 2))
        stock.paste(strip)
        stock.paste(ImageOps.flip(strip), (0, strip.height))
        stock.save(panorama/"rag_paper.webp", quality=86, method=6)


def cover_print(font, roman):
    w,h=1110,1630
    yy,xx=np.indices((h,w),dtype='f')
    fine=rng.normal(0,2.5,(h,w))
    weave=np.sin(xx*2.2+np.sin(yy*.4))*.8+np.cos(yy*2.1)*1.9
    edge=np.minimum.reduce([xx,w-1-xx,yy,h-1-yy])
    scuff=np.exp(-edge/19)*(12+np.maximum(0,noise(w,h,18))*86)
    corners=np.minimum.reduce([np.hypot(xx,yy),np.hypot(w-xx,yy),np.hypot(xx,h-yy),np.hypot(w-xx,h-yy)])
    worn=np.maximum(scuff,43*np.exp(-corners/69))
    channels=np.array([51,74,63])+ (weave+fine+noise(w,h,155)*12)[:,:,None]+worn[:,:,None]*np.array([1.35,.9,.45])
    img=Image.fromarray(channels.clip(0,255).astype('uint8')); d=ImageDraw.Draw(img)
    gold=(183,164,117)
    for inset,width in [(41,2),(53,1)]:
        d.rounded_rectangle((inset,inset,w-inset,h-inset),12,outline=(139,135,98),width=width)
    lettering(d,(w*.50,181),"青 山 村 走 访 手 记",font,35,gold)
    lettering(d,(w*.50,370),"上游",font,218,(224,211,162),tracking=14)
    lettering(d,(w*.50,536),"UPSTREAM",roman,40,gold,tracking=14)
    d.line((291,611,819,611),fill=(131,132,96),width=2)
    # Ink skips open cloth fibres; the binding hinge catches grime.
    arr=np.asarray(img).astype('f');mask=arr[:,:,0]>105
    skip=mask & (rng.random((h,w))<.12)
    arr[skip]=arr[skip]*.58+channels[skip]*.42
    arr-=np.exp(-((xx-81)/7)**2)[:,:,None]*14
    Image.fromarray(arr.clip(0,255).astype('uint8')).save(OUT/"cloth.jpg",quality=94)


def remaining_prints(font):
    # A single sheet for all seven detachable place tickets.
    labels=Image.new("RGB",(1024,7*130))
    for i,site in enumerate(SITES):
        arr=np.array([215,203,171])+(noise(1024,130,46)*15+rng.normal(0,2,(130,1024)))[:,:,None]
        strip=Image.fromarray(arr.clip(0,255).astype('uint8')); d=ImageDraw.Draw(strip)
        # Fill a physical-width slip, then atlas-pack at a common width.
        logical=Image.new("RGBA",(len(site["name"])*86+75,130),(0,0,0,0))
        lettering(ImageDraw.Draw(logical),(logical.width/2,62),site["name"],font,80,(48,48,37))
        glyphs=logical.resize((1024,130),Image.Resampling.LANCZOS)
        strip.paste(glyphs,(0,0),glyphs)
        labels.paste(strip,(0,i*130))
    labels.save(OUT/"tickets.jpg",quality=93)
    pic=Image.open(GAME/"assets/field_desk/views/library.webp").convert("L")
    pic=pic.resize((800,500),Image.Resampling.LANCZOS)
    gray=np.asarray(pic).astype("f")/255
    broad=gaussian_filter(gray,3.7)
    edge=np.clip((broad-gray)*3.3,0,.76)
    grain=noise(800,500,2)*.05
    density=np.clip((1-gray)*.64+edge+grain,0,1)
    photo=np.array([219,204,167])*(1-density[:,:,None])+np.array([57,57,49])*density[:,:,None]
    Image.fromarray(photo.astype('uint8')).save(OUT/"contact.jpg",quality=92)

    for key,word,color,ink in [
        ("entry",COPY["enter"]+"　→",(123,66,49),(239,224,189)),
        ("journal",COPY["journal"],(62,78,64),(224,208,162)),
        ("settings","　".join(COPY["settings"]),(62,78,64),(224,208,162))
    ]:
        w,h=(880,162) if key == "entry" else (440,136)
        yy,xx=np.indices((h,w),dtype='f')
        edge=np.minimum.reduce([xx,w-1-xx,yy,h-1-yy])
        rub=np.exp(-edge/9)*np.clip(noise(w,h,12)+.45,0,1)
        arr=np.array(color)+(noise(w,h,46)*10+rng.normal(0,3.0,(h,w)))[:,:,None]+rub[:,:,None]*np.array([62,55,40])
        slip=Image.fromarray(arr.clip(0,255).astype('uint8'))
        draw=ImageDraw.Draw(slip)
        draw.rectangle((7,7,w-8,h-8),outline=tuple(int(a*.72+b*.28) for a,b in zip(color,ink)),width=2)
        lettering(draw,(w/2,h*.49),word,font,75 if key == "entry" else 55,ink)
        slip.save(OUT/(key+".jpg"),quality=94)
    board=Image.open(GAME/"assets/textures/qingshan/timber.webp").rotate(90)
    board=ImageOps.grayscale(board.resize((1600,1024)))
    g=np.asarray(board).astype("f")/255
    yy,xx=np.indices(g.shape,dtype='f')
    grain=g*.82+.06+noise(1600,1024,66)*.09+rng.normal(0,.015,g.shape)
    wood=np.array([38,31,24])+np.array([108,78,56])*grain[:,:,None]
    # Overlapping partial cup rings have soaked into the worn finish.
    for cx,cy,rad in [(1118,424,155),(1132,432,159),(260,784,170)]:
        ring=np.hypot((xx-cx)*.97,yy-cy)
        deposit=np.exp(-((ring-rad)/3.3)**2)*np.clip(.45+noise(1600,1024,83),0,1)
        wood+=deposit[:,:,None]*np.array([29,24,15])
    for i in range(340):
        y=rng.integers(1024); x=rng.integers(1600); length=rng.integers(2,110)
        wood[y:y+1,x:x+length]+=rng.uniform(-11,15)
    Image.fromarray(wood.clip(0,255).astype('uint8')).save(OUT/"deskwood.jpg",quality=93)


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("cjk",type=Path)
    parser.add_argument("roman",type=Path)
    args=parser.parse_args()
    map_print(args.cjk,args.roman)
    cover_print(args.cjk,args.roman)
    remaining_prints(args.cjk)
    (OUT/"pins.json").write_text(json.dumps(PINS))
