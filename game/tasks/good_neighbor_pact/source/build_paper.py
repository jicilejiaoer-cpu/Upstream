"""Paint the three red-cloth ledger spreads, table folios, and the sixty household prints."""

from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from math import sin, cos, pi, exp
import random
import subprocess, shutil

TASK = Path(__file__).resolve().parents[1]
OUT = TASK / "assets"
FONT = TASK.parents[1] / "assets/fonts/village_print.otf"
# Use the full Song face where installed; the bundled map face is subsetted.
if shutil.which("fc-match"):
    full_font = subprocess.check_output(
        ["fc-match", "-f", "%{file}", "serif:lang=zh-cn"], text=True
    )
    if full_font:
        FONT = Path(full_font)
INK = "#383e32"
RED = "#8c3a30"
SUB = "#486153"
PAPER = "#e6d7ad"


def letters(size):
    return ImageFont.truetype(str(FONT), size)


def paper(size, seed):
    rng = random.Random(seed)
    w, h = size
    im = Image.new("RGB", size)
    tint = (230, 216, 179)
    im.putdata(
        [
            tuple(ch + delta for ch in tint)
            for delta in (
                rng.choice((-5, -3, -2, -1, 0, 0, 1, 2, 3, 4)) for _ in range(w * h)
            )
        ]
    )
    return im


def imprint(rng):
    im = Image.new("L", (118, 142), 0)
    d = ImageDraw.Draw(im)
    # Broken ink between the palm, thenar pad and the three finger joints.
    d.polygon(
        [
            (32, 64),
            (75, 57),
            (86, 71),
            (84, 95),
            (72, 121),
            (57, 135),
            (40, 132),
            (25, 108),
            (20, 84),
        ],
        fill=220,
    )
    d.ellipse((60, 72, 92, 117), fill=231)
    for bx, by, tipx, tipy, wide in [
        (34, 68, 19, 22, 9),
        (45, 59, 39, 8, 10),
        (57, 58, 59, 4, 10),
        (71, 61, 78, 15, 9),
        (83, 85, 107, 53, 10),
    ]:
        for start, end in [(0, 0.34), (0.38, 0.67), (0.71, 1)]:
            x = bx + (tipx - bx) * start
            y = by + (tipy - by) * start
            X = bx + (tipx - bx) * end
            Y = by + (tipy - by) * end
            d.line((x, y, X, Y), fill=rng.randint(201, 246), width=wide)
            d.ellipse(
                (X - wide / 2, Y - wide / 2, X + wide / 2, Y + wide / 2), fill=226
            )
    for box, a, b in [
        ((23, 40, 97, 106), 68, 169),
        ((12, 65, 83, 142), 235, 320),
        ((36, 71, 105, 150), 184, 266),
    ]:
        d.arc(box, a, b, fill=30, width=2)
    for _ in range(1300):
        x = rng.randrange(118)
        y = rng.randrange(142)
        if im.getpixel((x, y)) > 0:
            d.point((x, y), fill=rng.randrange(12, 142))
    if rng.random() < 0.5:
        im = im.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    return im.rotate(rng.uniform(-9, 10), Image.Resampling.BICUBIC)


def witness():
    im = paper((1240, 744), 600)
    d = ImageDraw.Draw(im)
    d.rectangle((15, 15, 1224, 729), outline="#93794d", width=3)
    d.text(
        (620, 61), "青山自然好邻居　六十户联名", fill=INK, font=letters(46), anchor="mm"
    )
    d.line((82, 101, 1156, 101), fill=RED, width=3)
    rng = random.Random(202209)
    for row in range(5):
        for col in range(12):
            n = row * 12 + col + 1
            x = 84 + col * 97
            y = 162 + row * 109
            hand = imprint(rng).resize(
                (61 + rng.randrange(8), 76 + rng.randrange(9)), Image.Resampling.LANCZOS
            )
            pigment = (
                rng.randrange(138, 171),
                rng.randrange(46, 67),
                rng.randrange(39, 54),
            )
            im.paste(
                pigment,
                (
                    x - hand.width // 2,
                    y - 37,
                    x - hand.width // 2 + hand.width,
                    y - 37 + hand.height,
                ),
                hand,
            )
            d.text((x, y + 57), f"{n:02d}", font=letters(17), anchor="mm", fill=INK)
    d.text(
        (620, 693),
        "二〇二二年秋　·　山下得利，反哺山上",
        font=letters(25),
        anchor="mm",
        fill=SUB,
    )
    im.thumbnail((1024, 1024), Image.Resampling.LANCZOS)
    im.save(OUT / "sixty_households.webp", quality=91)


PAGES = [
    (
        "一怕抽成",
        "小户也要过日子",
        "农家乐",
        "旺季有客，淡季仍要买菜。",
        "小卖部",
        "按营收一刀切，薄利难撑。",
        "按规模商量",
    ),
    (
        "二怕糊涂账",
        "善水钱去了哪里",
        "竹编坊",
        "捐出去的钱用到了哪片山？",
        "茶宿",
        "谁来对账，邻里都能看吗？",
        "每季可查账",
    ),
    (
        "三怕搭便车",
        "守规矩也该有客",
        "农家乐",
        "不用一次性牙刷，怕挨差评。",
        "手作坊",
        "隔壁没签约，也能分走客人。",
        "挂牌有导览",
    ),
]


def ledger(i, data):
    title, sub, b1, body1, b2, body2, footer = data
    im = paper((1024, 600), 9 + i)
    d = ImageDraw.Draw(im)
    for a in [12, 518]:
        d.rectangle((a, 14, a + 489, 583), outline="#b79871", width=2)
    d.rectangle((506, 0, 516, 600), fill="#a48b67")
    d.text((255, 68), "周嫂 · 商户红账", fill=RED, font=letters(44), anchor="mm")
    d.text((264, 134), title, fill=INK, font=letters(55), anchor="mm")
    d.text((254, 205), sub, fill=SUB, font=letters(32), anchor="mm")
    for line, y in enumerate(range(250, 554, 41)):
        d.line((42, y, 473, y), fill="#bba47b", width=2)
        words = [
            "走访户　茶宿　农家乐",
            "铺面小　进项薄",
            "城里客多　口碑要紧",
            "记下实情　带去议约",
        ][line % 4]
        d.text((60, y - 2), words, fill=INK, font=letters(23), anchor="lm")
    for j, (who, body) in enumerate([(b1, body1), (b2, body2)]):
        y = 76 + j * 189
        d.text((570, y), who, fill=RED, font=letters(39))
        d.text((569, y + 66), body[:8], fill=INK, font=letters(27))
        d.text((569, y + 105), body[8:], fill=INK, font=letters(27))
        d.line((559, y + 155, 966, y + 155), fill="#b59b71", width=2)
    d.text((761, 511), footer, font=letters(37), anchor="mm", fill=SUB)
    im.save(OUT / f"ledger_{i}.webp", quality=88)


CLAUSES = [
    ("壹", "阶梯反哺", "5%—10%", "按规模自愿反哺"),
    ("贰", "绿色底线", "三项约定", "减塑 · 分类 · 隔油"),
    ("叁", "导览公账", "每季公开", "挂牌导流 · 扫码查账"),
]


def folio(i, data):
    digits, head, large, foot = data
    im = paper((440, 506), 30 + i)
    d = ImageDraw.Draw(im)
    d.rectangle((13, 13, 427, 492), outline="#947f57", width=3)
    d.text((220, 63), "青山 · 绿色反哺公约", fill=SUB, font=letters(25), anchor="mm")
    d.line((32, 105, 406, 105), fill=RED, width=3)
    d.ellipse((175, 124, 265, 214), outline=RED, width=4)
    d.text((220, 171), digits, fill=RED, font=letters(48), anchor="mm")
    d.text((220, 261), head, fill=INK, font=letters(56), anchor="mm")
    d.text((220, 354), large, fill=SUB, font=letters(47), anchor="mm")
    d.text((220, 445), foot, fill=INK, font=letters(26), anchor="mm")
    im.save(OUT / f"clause_{i}.webp", quality=87)


if __name__ == "__main__":
    witness()
    for i, data in enumerate(PAGES):
        ledger(i, data)
    for i, data in enumerate(CLAUSES):
        folio(i, data)
