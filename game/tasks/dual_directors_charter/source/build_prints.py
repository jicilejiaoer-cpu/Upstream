"""Build lacquer seal impressions, a two-phase catchment plan, paired charters and an ink-wash bus livery."""

from pathlib import Path
from math import pi, sin, cos
import random, shutil, subprocess
from PIL import Image, ImageDraw, ImageFont, ImageOps, ImageFilter

TASK = Path(__file__).resolve().parents[1]
A = TASK / "assets"
SHARED = TASK.parents[1] / "assets"
font = SHARED / "fonts/village_print.otf"
if shutil.which("fc-match"):
    font = Path(
        subprocess.check_output(
            ["fc-match", "-f", "%{file}", "serif:lang=zh-cn"], text=True
        )
    )


def f(n):
    return ImageFont.truetype(str(font), n)


def txt(d, x, y, s, n, color, anc="mm"):
    d.text((x, y), s, font=f(n), fill=color, anchor=anc)


def save(im, name):
    im.thumbnail((1024, 1024), Image.Resampling.LANCZOS)
    im.save(A / (name + ".webp"), quality=89)


PAPER = "#e7dabe"
INK = "#354a42"
VERM = "#994d37"
MOSS = "#56785e"
im = Image.new("RGB", (1050, 730), PAPER)
d = ImageDraw.Draw(im)
d.rectangle((15, 15, 1035, 714), outline="#9c8863", width=3)
txt(d, 49, 59, "SHANSHUI  /  02", 23, MOSS, "lm")
txt(d, 526, 90, "善水基金二期 · 八百亩扩面图", 54, INK)
d.line((47, 144, 1000, 144), fill=VERM, width=3)
terrain = ImageOps.fit(
    Image.open(SHARED / "textures/qingshan/valley.webp").convert("L"), (690, 455)
)
terrain = ImageOps.colorize(
    ImageOps.autocontrast(terrain), black="#858c71", white="#e7e0bf"
)
im.paste(terrain, (49, 169))
original = [
    (165, 329),
    (221, 274),
    (302, 294),
    (385, 326),
    (409, 377),
    (351, 443),
    (274, 454),
    (205, 416),
]
extra = [
    (315, 255),
    (418, 214),
    (516, 237),
    (615, 209),
    (677, 271),
    (652, 337),
    (692, 400),
    (581, 456),
    (493, 437),
    (445, 381),
    (397, 314),
]
overlay = Image.new("RGBA", im.size)
od = ImageDraw.Draw(overlay)
od.polygon(original, fill=(76, 103, 72, 158), outline="#354e43", width=5)
od.polygon(extra, fill=(187, 133, 63, 116), outline="#9b683e", width=5)
im.paste(overlay, (0, 0), overlay)
d = ImageDraw.Draw(im)
creek = [
    (654, 185),
    (630, 249),
    (551, 284),
    (528, 339),
    (468, 366),
    (438, 427),
    (354, 460),
    (301, 520),
    (207, 550),
    (148, 605),
]
d.line(creek, fill="#d1ddd0", width=11)
d.line(creek, fill="#557977", width=5)
for x, y, label in [
    (301, 367, "首期核心林"),
    (517, 297, "二期竹坡"),
    (340, 543, "龙坞水库"),
]:
    d.rounded_rectangle((x - 66, y - 20, x + 66, y + 20), radius=4, fill="#e5ddbf")
    txt(d, x, y, label, 23, INK)
d.line((761, 181, 761, 622), fill="#b9aa86", width=2)
txt(d, 873, 230, "信托管护", 36, INK)
txt(d, 868, 333, "首期 500 亩", 29, MOSS)
txt(d, 868, 422, "二期 800 亩", 35, VERM)
txt(d, 874, 526, "连片竹林", 28, INK)
txt(d, 874, 574, "启动金 5 筹", 25, INK)
d.line((49, 651, 1000, 651), fill="#9a9574", width=2)
txt(d, 525, 677, "青山学堂联席核定　 ·　保护范围示意", 24, MOSS)
save(im, "expansion_map")
for i, unit, title, lines in [
    (
        0,
        "青山自然学校",
        "环境顾问",
        ["涉水涉林项目", "水质负荷与暗夜生物", "保留生态一票否决"],
    ),
    (
        1,
        "融设计图书馆",
        "美学顾问",
        ["公共建筑与导视", "竹木夯土青瓦就地取材", "严控夜间高色温眩光"],
    ),
]:
    im = Image.new("RGB", (536, 616), PAPER)
    d = ImageDraw.Draw(im)
    d.rectangle((12, 12, 521, 602), outline="#a89168", width=3)
    txt(d, 268, 50, "青山村 · 双顾问治理章程", 24, MOSS)
    txt(d, 268, 134, title, 65, INK)
    txt(d, 268, 202, unit, 31, VERM)
    d.line((41, 245, 495, 245), fill="#aa8b62", width=3)
    for j, line in enumerate(lines):
        txt(d, 268, 297 + j * 62, line, 31 if len(line) > 9 else 35, INK)
    txt(d, 268, 536, "联 席 议 定", 22, MOSS)
    save(im, "mandate_" + str(i))
    im = Image.new("RGBA", (220, 183), (255, 255, 255, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((8, 8, 210, 174), radius=9, outline="#a44134", width=7)
    d.rounded_rectangle((18, 18, 200, 165), radius=4, outline="#a44134", width=3)
    txt(d, 110, 72, title[:2], 54, "#a44134")
    txt(d, 110, 132, "审定", 42, "#a44134")
    r = random.Random(48 + i)
    for _ in range(473):
        d.point((r.randrange(220), r.randrange(183)), fill=(255, 255, 255, 0))
    im.save(A / ("imprint_" + str(i) + ".webp"), lossless=True)
# The same dry-brush body stripe and the two characters of the service plate appear on both real vehicles.
im = Image.new("RGB", (1152, 235), "#d9d4b6")
d = ImageDraw.Draw(im)
for layer, (y, c) in enumerate([(115, "#a5b19a"), (143, "#839a86"), (166, "#5c7d70")]):
    points = []
    for x in range(-6, 1160, 5):
        w = y + sin(x * 0.015 + layer) * 23 + sin(x * 0.036 + layer * 0.5) * 9
        points.append((x, round(w)))
    d.polygon(points + [(1160, 235), (-6, 235)], fill=c)
d.rectangle((41, 40, 63, 118), fill="#8c5140")
txt(d, 88, 68, "青山共乘", 52, INK, "lm")
txt(d, 92, 122, "青山学堂　⇄　石扶梯", 27, INK, "lm")
txt(d, 1090, 66, "萤火虫校车", 40, INK, "rm")
save(im, "bus_livery")
im = Image.new("RGB", (760, 257), "#364b3f")
d = ImageDraw.Draw(im)
d.rectangle((8, 8, 750, 246), outline="#d9ccac", width=3)
txt(d, 380, 60, "青山夜学 · 静音步道", 40, "#ede2c4")
txt(d, 380, 137, "石扶梯　穹宇萤观测点", 50, "#efe0b7")
txt(d, 380, 207, "灯光熄灭　脚步放轻", 28, "#d0c9a3")
save(im, "trail_sign")
