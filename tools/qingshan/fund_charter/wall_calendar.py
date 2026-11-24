"""Paint a 2015 farm-house wall calendar and two faded New Year paper strips."""

import calendar
import math
from pathlib import Path
import random
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[3]
DEST = ROOT / "game/tasks/fund_charter/assets/wall_calendar.png"
rng = random.Random(201503)
im = Image.new("RGBA", (1050, 925))
draw = ImageDraw.Draw(im)
ink = (68, 66, 54)
paper = (208, 196, 159)


def font(size):
    return ImageFont.truetype(str(ROOT / "game/assets/fonts/village_print.otf"), size)


def brush(x, y, dx, dy, width, fill):
    length = math.hypot(dx, dy)
    nx, ny = -dy * width / length, dx * width / length
    draw.polygon(
        [
            (x, y),
            (x + dx * 0.32 + nx, y + dy * 0.32 + ny),
            (x + dx * 0.65 + nx * 0.7, y + dy * 0.65 + ny * 0.7),
            (x + dx, y + dy),
            (x + dx * 0.43 - nx * 0.6, y + dy * 0.43 - ny * 0.6),
        ],
        fill=fill,
    )


# Three physical papers mounted on the same plane as their wooden backing.
draw.rectangle((188, 0, 862, 924), fill=paper)
draw.rectangle((214, 23, 836, 900), outline=(135, 119, 89), width=2)
for x, text in [(85, "竹报平安"), (965, "春回大地")]:
    draw.rectangle((x - 62, 86, x + 62, 907), fill=(140, 59, 46))
    draw.rectangle((x - 52, 96, x + 52, 897), outline=(172, 93, 68), width=2)
    for j, char in enumerate(text):
        draw.text(
            (x, 198 + 175 * j), char, font=font(90), anchor="mm", fill=(52, 50, 41)
        )
# Bamboo sprays in dry ink above the tear-off date sheet.
for x0, y0, lean, height in [
    (280, 585, 0.52, 515),
    (341, 588, 0.25, 405),
    (263, 580, 0.12, 440),
    (394, 575, -0.14, 290),
]:
    nodes = []
    for k in range(11):
        t = k / 10
        x = x0 + t * height * lean + 18 * math.sin(t * 2)
        y = y0 - t * height
        nodes.append((x, y))
    for k, ((x, y), (ex, ey)) in enumerate(zip(nodes, nodes[1:])):
        tone = rng.randint(69, 103)
        color = (tone - 8, tone + 1, tone - 11)
        draw.line((x, y, ex, ey + 2), fill=color, width=max(2, 9 - k // 2))
        draw.line((ex - 4, ey + 2, ex + 4, ey), fill=ink, width=2)
        if k < 3:
            continue
        side = rng.choice([-1, 1])
        length = rng.randint(48, 132)
        for j in range(1, 6):
            t = j / 5
            sx = ex + side * length * t
            sy = ey - 44 * t + 27 * t * t
            draw.line((ex, ey, sx, sy), fill=color, width=2)
            for sign in (-1, 1):
                brush(
                    sx,
                    sy,
                    side * rng.uniform(14, 41),
                    sign * rng.uniform(18, 46),
                    rng.uniform(2, 5),
                    color,
                )
draw.text((755, 98), "青", font=font(45), anchor="mm", fill=ink)
draw.text((755, 152), "山", font=font(45), anchor="mm", fill=ink)
draw.rectangle((741, 193, 766, 220), outline=(142, 69, 49), width=3)
draw.text((753, 207), "山", font=font(17), anchor="mm", fill=(142, 69, 49))
draw.rectangle(
    (244, 579, 806, 874), fill=(226, 215, 185), outline=(172, 158, 127), width=2
)
draw.text((268, 586), "2015", font=font(48), fill=(120, 57, 46))
draw.text((778, 593), "三月", font=font(36), anchor="rt", fill=ink)
draw.line((263, 649, 785, 649), fill=(150, 132, 103), width=2)
for col, c in enumerate("日一二三四五六"):
    draw.text((293 + col * 77, 669), c, font=font(22), anchor="mm", fill=ink)
for row, week in enumerate(
    calendar.Calendar(firstweekday=6).monthdayscalendar(2015, 3)
):
    for col, day in enumerate(week):
        if day:
            draw.text(
                (293 + col * 77, 706 + row * 33),
                str(day),
                font=font(25),
                anchor="mm",
                fill=(126, 63, 48) if not col else ink,
            )
# Handled paper has fine uneven fibres, different on every sheet.
pix = im.load()
for _ in range(175000):
    x, y = rng.randrange(im.width), rng.randrange(im.height)
    r, g, b, a = pix[x, y]
    if a:
        n = rng.choice((-12, -8, 6, 9))
        pix[x, y] = (r + n, g + n, b + n, a)
im.save(DEST, optimize=True)
