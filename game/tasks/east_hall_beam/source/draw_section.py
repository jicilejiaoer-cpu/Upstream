"""Print a task-scale, annotated section of the Dongwu timber frame onto warm tracing paper."""

from pathlib import Path
from random import Random
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[4]
font_file = ROOT / "game/assets/fonts/village_print.otf"


def font(size):
    return ImageFont.truetype(str(font_file), size)


w, h = 1024, 670
rng = Random(1968)
paper = Image.new("RGB", (w, h))
paper.putdata([(v + 4, v, v - 13) for v in [rng.randint(220, 228) for _ in range(w * h)]])
d = ImageDraw.Draw(paper)
ink = "#45555b"
red = "#98604b"
blue = "#687f81"
d.rectangle((19, 17, w - 18, h - 18), outline=blue, width=2)
d.text((43, 30), "东坞礼堂保护性修缮剖面图", fill=ink, font=font(36))
d.text((677, 44), "青山　／　2017 · 秋", fill=ink, font=font(19))
d.line((42, 92, 982, 92), fill=blue, width=2)
d.text((58, 137), "A — A", fill=blue, font=font(20))


def line(xy, c=ink, n=3):
    d.line(xy, fill=c, width=n)


# The 16.8m x 8.6m eleven-bay hall is a survey approximation, drawn at the relative scale.
for x in [147, 274, 750, 877]:
    d.rectangle((x - 5, 312, x + 5, 474), outline=ink, width=2)
    d.rectangle((x - 13, 462, x + 13, 480), outline=ink, width=2)
for offset in (0, 9, 19):
    line([(118, 320 + offset), (512, 147 + offset), (906, 320 + offset)], ink, 3)
for x in range(147, 878, 34):
    height = 320 - 173 * (1 - abs(x - 512) / 394)
    line([(x, height - 6), (x + 2, height + 15)], blue, 1)
line((146, 347, 878, 347), ink, 6)
line([(247, 344), (397, 223), (513, 345), (628, 223), (777, 344)], ink, 5)
line((513, 168, 513, 346), ink, 5)
line((118, 478, 905, 478), ink, 3)
for x in (147, 274, 513, 750, 877):
    line((x, 485, x, 507), blue, 2)
line((147, 503, 877, 503), blue, 2)
for n, point, label, xy in [
    ("01", (145, 347), "山墙门楼留存", (64, 383)),
    ("02", (626, 223), "老杉木原梁留存", (714, 155)),
    ("03", (748, 455), "柱脚榫卯墩接", (782, 406)),
]:
    x, y = point
    tx, ty = xy
    d.ellipse((x - 10, y - 8, x + 10, y + 8), outline=red, width=3)
    line([(x, y), (tx + 10, ty + 13)], red, 2)
    d.text((tx, ty), n + " " + label, fill=red, font=font(18), stroke_width=1, stroke_fill="#e0dac7")
d.text((43, 533), "屋架与柱脚　｜　传统木作节点复核", fill=ink, font=font(23))
d.text((43, 587), "竹　　丝　　土　　铜　　纸", fill=blue, font=font(22))
d.rectangle((695, 530, 976, 634), outline=ink, width=1)
line((695, 582, 976, 582), ink, 1)
d.text((715, 542), "青山村 · 东坞", fill=ink, font=font(23))
d.text((715, 594), "修缮记录　06 / A", fill=red, font=font(21))
paper.save(ROOT / "game/tasks/east_hall_beam/assets/hall_section.webp", quality=91, method=6)
