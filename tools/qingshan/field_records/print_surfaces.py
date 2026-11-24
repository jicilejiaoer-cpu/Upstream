"""Bake the original paper, clay and glass markings for the field record models.
Run with Python, Pillow and NumPy before running model.py in Blender.
"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageOps

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / 'build/field_records'
OUT.mkdir(parents=True, exist_ok=True)
PEN = ROOT / 'game/assets/field_desk/register/visit_hand.ttf'
rng = np.random.default_rng(1958)


def grain(w, h, cell):
    data = rng.integers(0, 256, (max(2,h//cell),max(2,w//cell)), dtype='uint8')
    return np.asarray(Image.fromarray(data).resize((w,h),Image.Resampling.BICUBIC)) / 255 - .5


def surface(w,h,base,coarse,fine):
    patina = coarse*grain(w,h,43) + 7*grain(w,h,12) + rng.normal(0,fine,(h,w))
    return Image.fromarray((np.array(base) + patina[:,:,None]).clip(0,255).astype('uint8'))


def ink(draw,pos,text,size,colour='#3d3930',anchor='mm'):
    draw.text(pos,text,font=ImageFont.truetype(str(PEN),size),fill=colour,anchor=anchor,stroke_width=1 if size>=23 else 0)


def page(side):
    w,h=512,640
    im=surface(w,h,(217,197,151),11,2.8)
    px=np.asarray(im).astype(float)
    y,x=np.indices((h,w))
    fold = x if side == 'right' else w-1-x
    wear = np.maximum.reduce([np.exp(-fold/19)*35,np.exp(-np.minimum(y,h-y)/17)*17,
                              np.exp(-np.minimum(x,w-x)/26)*14])
    rings=np.abs(np.hypot(x-w*.94,y-h*.11)-w*.20)
    wear += np.exp(-rings/2.1)*5.4
    im=Image.fromarray((px-wear[:,:,None]).clip(0,255).astype('uint8'))
    d=ImageDraw.Draw(im)
    # The lattice and columns are ruled in red, the entries in faded lampblack.
    ink(d,(w*.49,55),'青 山 村' if side=='left' else '冬 末',46)
    ink(d,(w*.50,101),'旧 册 记 录' if side=='left' else '竹 料',18,'#75614a')
    d.line((42,130,466,130),fill='#724a3e',width=4)
    d.line((42,138,466,138),fill='#ac8070',width=2)
    for x0 in [42,62,228,320,411,466]:
        d.line((x0,135,x0+1,564),fill='#986756',width=3)
    for n in range(11):
        yy=148+n*40
        d.line((41,yy,465,yy-1),fill='#916c55',width=3)
    # Only glyphs of the project's embedded pen are used.
    labels=['竹料','余存','旧料','小院','库','本年','合']
    blank=im.copy()
    for i in range(7 if side=='left' else 5):
        y0=167+i*40
        ink(d,(80+i%3*2,y0),labels[(i+(0 if side=='left' else 3))%len(labels)],25,anchor='lm')
        ink(d,(285,y0+1),str((24+31*i+(9 if side=='left' else 15))%103),24,'#52463b')
        ink(d,(366,y0),str((13*i+4)%68),23,'#53473c')
    if side=='left':
        d.rounded_rectangle((324,475,412,543),radius=3,outline='#a1513d',width=5)
        ink(d,(368,508),'青山',31,'#9d4938')
    else:
        for y0 in (466,474): d.line((69,y0,454,y0-3),fill='#985646',width=2)
    ink(d,(w/2,597),'一 四' if side=='left' else '一 七',17,'#73644d')
    ink(ImageDraw.Draw(blank),(w/2,597),'一 四' if side=='left' else '一 七',17,'#73644d')
    blank.save(OUT/f'page_{side}_pending.png')
    im.save(OUT/f'page_{side}.png')


def sample_ticket():
    im=surface(400,292,(222,200,147),12,3)
    d=ImageDraw.Draw(im)
    d.rectangle((13,13,386,278),outline='#98745a',width=4)
    d.line((30,90,371,90),fill='#9a7860',width=3)
    ink(d,(201,54),'龙 坞 库 岸',29)
    # Original pen strokes for the specimen title, 水样.
    def strokes(x,y,scale,lines):
        for pts in lines:
            d.line([(x+a*scale,y+b*scale) for a,b in pts],fill='#3c453d',width=6,joint='curve')
    strokes(96,114,1.36,[[(28,1),(29,52),(24,56),(19,53)],[(2,20),(19,16),(14,31),(5,42)],
                           [(29,14),(37,28),(51,44)],[(47,12),(34,23)]])
    strokes(213,114,1.36,[[(1,17),(22,16)],[(13,4),(12,54)],[(12,19),(1,37)],[(14,22),(22,29)],
                           [(29,4),(33,12)],[(47,3),(42,12)],[(25,15),(52,14)],[(27,25),(49,24)],
                           [(24,36),(53,35)],[(38,15),(37,54)]])
    d.line((28,214,370,214),fill='#977e61',width=2)
    ink(d,(200,245),'07     /     014',21,'#53483c')
    im.save(OUT/'sample_ticket.png')


page('left'); page('right'); sample_ticket()
for name,base,fleck in [('clay',(156,130,99),30),('cork',(140,98,56),40),('tile',(72,78,72),19),
                         ('cloth',(58,69,69),9),('cinder',(60,50,40),20),('stone',(105,104,90),19)]:
    im=surface(256,256,base,24,5)
    d=ImageDraw.Draw(im)
    for i in range(560):
        x,y=rng.integers(0,256,2)
        delta=int(rng.uniform(-fleck,fleck))
        tone=tuple(int(np.clip(c+delta,0,255)) for c in base)
        d.line((int(x),int(y),int(x)+int(rng.integers(1,6)),int(y)+int(rng.integers(-2,3))),fill=tone,width=int(rng.integers(1,4)))
    im.save(OUT/f'{name}.png')
    if name in ('clay','stone','tile'):
        cold = ImageOps.colorize(im.convert('L'), '#222a2b', '#d1cec1')
        cold.save(OUT/f'{name}_cold.png')
