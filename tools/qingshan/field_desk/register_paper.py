"""Print the two registry leaves and the field visit slip used by the 3D notebook."""
import argparse
import json
from functools import lru_cache
from zlib import crc32
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageOps

ROOT = Path(__file__).resolve().parents[3]
GAME = ROOT / "game"
OUTPUT = GAME / "assets/field_desk/register"
WORDS = json.loads((GAME / "data/field_register.json").read_text())
CHOICES = json.loads((GAME / "data/book_progress.json").read_text())
COVER = json.loads((GAME / "data/field_book.json").read_text())
INK = (58, 63, 48)
LIGHT_INK = (102, 103, 77)
RED = (137, 61, 47)
RULE = (153, 155, 122)
RNG = np.random.default_rng(201402)


def grain(w, h, step):
    samples = RNG.integers(0, 256, (max(2, h//step), max(2, w//step)), dtype=np.uint8)
    tile = Image.fromarray(samples).resize((w, h), Image.Resampling.BICUBIC)
    return np.asarray(tile).astype(float)/255 - 0.5


def stock(w, h, base, spine="", slip=False):
    yy, xx = np.indices((h, w), dtype=float)
    edge = np.minimum.reduce((xx, w-xx, yy, h-yy))
    fibre = grain(w,h,78)*9 + grain(w,h,6)*3.7 + RNG.normal(0,1.8,(h,w))
    paper = np.array(base) + fibre[:,:,None]
    paper -= np.exp(-edge/19)[:,:,None]*np.array([16,21,23])
    if spine:
        dist = w-xx if spine=="right" else xx
        paper -= np.exp(-dist/35)[:,:,None]*np.array([27,28,24])
    # The corners have picked up fingers and damp. The middle stays readable.
    grime = np.exp(-np.hypot((w-xx)*.74,(h-yy)*1.1)/100)
    paper -= (grime*(.60+grain(w,h,29)))[:,:,None]*np.array([24,34,41])
    if slip:
        fold = yy-h*.54 + np.sin(xx*.011)*1.5
        paper += (np.exp(-(fold/2.4)**2)*16-np.exp(-((fold-3.3)/3.5)**2)*13)[:,:,None]
    else:
        ring = np.hypot((xx+w*.02)*.97,(yy-h*.76)*1.12)
        paper -= (np.exp(-((ring-107)/3.6)**2)*(.48+grain(w,h,47)))[:,:,None]*np.array([16,22,27])
    return Image.fromarray(np.uint8(np.clip(paper, 0, 255)))


def mark(d, xy, string, px, fill=INK, anchor="mm", numeral=False):
    font = ImageFont.truetype(str(LATIN if numeral else CJK), px)
    d.text(xy, string, font=font, fill=fill, anchor=anchor)


@lru_cache(maxsize=24)
def hand_font(px):
    return ImageFont.truetype(str(OUTPUT / "visit_hand.ttf"), px)


def pen_note(sheet, xy, words, size, pigment=(52, 63, 62), align="left"):
    """Let pressure, joins and the paper grain show through the handwritten entries."""
    seed = crc32(words.encode("utf-8"))
    pen = np.random.default_rng(seed)
    font = hand_font(size)
    widths = [font.getlength(c) * pen.uniform(.87, .99) for c in words]
    x, y = xy
    if align == "center":
        x -= sum(widths) / 2
    elif align == "right":
        x -= sum(widths)
    mask = Image.new("L", sheet.size)
    for i, (ch, advance) in enumerate(zip(words, widths)):
        tile = Image.new("L", (size*2, size*2))
        baseline = size + pen.uniform(-.025, .025) * size
        ImageDraw.Draw(tile).text((size, baseline), ch, font=font,
                                  fill=int(pen.integers(221, 247)), anchor="mm")
        tile = tile.rotate(pen.uniform(-2.8, 3.4), Image.Resampling.BICUBIC)
        bbox = tile.getbbox()
        if bbox:
            patch = tile.crop(bbox)
            dest = (round(x + advance/2 - size) + bbox[0], round(y - size - i*.45) + bbox[1])
            mask.paste(patch, dest, patch.point(lambda v: 255 if v else 0))
        x += advance
    bounds = mask.getbbox()
    if not bounds:
        return
    alpha = np.asarray(mask.crop(bounds), dtype=float) / 255
    paper = np.asarray(sheet.crop(bounds), dtype=float)
    pressure = np.clip(alpha * pen.normal(.98, .027, alpha.shape), 0, 1)[:,:,None]
    ink = np.array(pigment) * (.64 + paper.mean(axis=2, keepdims=True) / 650)
    sheet.paste(Image.fromarray(np.uint8(paper * (1-pressure) + ink * pressure)), bounds)


def line(d, xy, color=RULE, width=2):
    d.line(xy, fill=color, width=width)


def etched_view():
    image = Image.open(GAME / "assets/field_desk/views/library.webp").convert("L")
    image = ImageOps.fit(image, (560,178), centering=(.48,.64))
    image = ImageOps.autocontrast(image, cutoff=1)
    g=np.asarray(image).astype(float)/255
    detail = np.asarray(image.filter(ImageFilter.GaussianBlur(4))).astype(float)/255-g
    y,x = np.indices(g.shape)
    ink = np.clip((1-g)*.23 + np.maximum(detail,0)*2.25 + (1-g)*(.5+.5*np.sin(x*1.71+y*.83))*.25,0,.78)
    boundary=np.minimum.reduce([x,559-x,y,177-y])
    return Image.fromarray(np.uint8(ink*np.minimum(1,boundary/8)*255))


def leaf(right):
    w,h=768,1024
    img = stock(w,h,(228,218,184) if not right else (234,225,196),"left" if right else "right")
    d = ImageDraw.Draw(img)
    mark(d,(69,67),WORDS["place"],23,LIGHT_INK,"lm")
    mark(d,(699,67),"02" if right else "01",27,LIGHT_INK,"rm",True)
    line(d,(68,94,700,94),INK,3)
    line(d,(68,101,700,101),RULE,1)
    mark(d,(67,178),WORDS["new" if right else "stub"],76,INK,"lm")
    pen_note(img, (69, 259), WORDS["season"], 38)
    if right:
        line(d,(67,316,700,316))
        mark(d,(67,367),WORDS["first_line"],34,INK,"lm")
        # Staves for the record's disposition and, if required, a red correction.
        for y in (482,558,635):
            line(d,(68,y,699,y),(182,178,149),1)
        mark(d,(382,735),WORDS["seal_area"],25,RED)
        pen_note(img, (381, 820), CHOICES["start"], 64, RED, "center")
        line(d,(241,867,522,866),RED,2)
        # Faint printed registration corners around the seal, with an open centre.
        for x,dx in ((525,1),(660,-1)):
            for y,dy in ((724,1),(868,-1)):
                line(d,(x,y,x+dx*18,y),(162,107,83),2)
                line(d,(x,y,x,y+dy*18),(162,107,83),2)
    else:
        img.paste((67,69,52),(91,300,651,478),etched_view())
        pen_note(img, (649, 499), WORDS["hall_caption"], 28, align="right")
        mark(d,(68,552),WORDS["bookmark"],29,LIGHT_INK,"lm")
        line(d,(68,700,699,700),RULE,1)
        pen_note(img, (384, 839), CHOICES["keep"], 65, align="center")
        line(d,(251,879,514,876),LIGHT_INK,2)
        line(d,(255,883,443,882),(158,151,122),1)
    line(d,(68,932,699,932),RULE,2)
    mark(d,(69,963),WORDS["new_leaf" if right else "counterfoil"],22,LIGHT_INK,"lm")
    return img


def slip():
    w,h=720,1056
    img=stock(w,h,(222,214,181),slip=True)
    d=ImageDraw.Draw(img)
    for y in range(50,1018,18):
        line(d,(44,y,44,y+8),(159,135,99),2)
    mark(d,(92,86),WORDS["place"],25,LIGHT_INK,"lm")
    mark(d,(90,181),WORDS["slip"],67,INK,"lm")
    line(d,(91,242,662,242),INK,4)
    line(d,(91,252,662,252),RULE,1)
    pen_note(img, (91, 294), WORDS["season"], 39)
    mark(d,(92,392),WORDS["stopped"],34,LIGHT_INK,"lm")
    line(d,(92,535,663,535),RULE,2)
    mark(d,(92,622),WORDS["count_label"],34,LIGHT_INK,"lm")
    line(d,(92,754,663,754),RULE,2)
    pen_note(img, (88, 889), COVER["continue"], 79, RED)
    d.line([(395,899),(429,897),(462,899),(521,895),(572,897),(606,894)],
           fill=RED, width=3, joint="curve")
    d.line([(586,882),(608,894),(588,908)], fill=RED, width=3, joint="curve")
    return img


if __name__ == "__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("serif",type=Path)
    parser.add_argument("roman",type=Path)
    args=parser.parse_args()
    CJK,LATIN=args.serif,args.roman
    OUTPUT.mkdir(parents=True,exist_ok=True)
    for name,paper in (("left",leaf(False)),("right",leaf(True)),("reading_slip",slip())):
        paper.save(OUTPUT/(name+".webp"),quality=92,method=6)
