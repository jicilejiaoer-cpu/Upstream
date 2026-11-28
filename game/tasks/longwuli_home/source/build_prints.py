"""Print the two generations of notice, cooking labels, class cards and manager's appointment."""

from pathlib import Path
import random, shutil, subprocess
from PIL import Image, ImageOps, ImageFont, ImageDraw, ImageEnhance

TASK = Path(__file__).resolve().parents[1]
A = TASK / "assets"
FONT = TASK.parents[1] / "assets/fonts/village_print.otf"
if shutil.which("fc-match"):
    FONT = Path(
        subprocess.check_output(
            ["fc-match", "-f", "%{file}", "serif:lang=zh-cn"], text=True
        )
    )


def f(size):
    return ImageFont.truetype(str(FONT), size)


def put(d, x, y, text, size, color, anchor="mm"):
    d.text((x, y), text, font=f(size), fill=color, anchor=anchor)


INK = "#38453b"
RED = "#924837"
GREEN = "#586556"
PAPER = "#e8d9b8"


def base(w, h, bg=PAPER):
    im = Image.new("RGB", (w, h), bg)
    d = ImageDraw.Draw(im)
    return im, d


def save(im, name):
    im.save(A / (name + ".webp"), quality=89)


def outline(d, w, h):
    d.rectangle((14, 14, w - 15, h - 15), outline="#ae936b", width=3)


im, d = base(530, 720, "#e0d5b9")
d.rectangle((21, 22, 508, 698), outline="#344a51", width=3)
for x, y, w, h in [
    (40, 115, 130, 12),
    (40, 152, 401, 4),
    (80, 502, 390, 8),
    (40, 546, 160, 5),
]:
    d.rectangle((x, y, x + w, y + h), fill="#466075")
put(d, 39, 61, "LWL STUDIO", 48, "#384c59", "lm")
put(d, 42, 211, "OPEN MIC", 71, "#364b56", "lm")
put(d, 43, 296, "AFTER / HOURS", 49, "#364b56", "lm")
put(d, 43, 405, "RSVP ONLY", 53, RED, "lm")
put(d, 44, 609, "23:00  ///  TERRACE", 33, INK, "lm")
put(d, 42, 656, "COMMUNITY LAB  ·  VOL. 08", 22, GREEN, "lm")
save(im, "poster_before")
im, d = base(530, 720)
outline(d, 530, 720)
put(d, 265, 72, "青 山 邻 里", 47, RED)
put(d, 265, 155, "来坐，一起学", 68, INK)
pic = ImageOps.fit(
    Image.open(TASK.parents[1] / "assets/textures/qingshan/ref-N01_01.webp").convert(
        "L"
    ),
    (454, 193),
)
pic = ImageOps.colorize(ImageOps.autocontrast(pic), black="#5c6353", white="#e9dbb8")
im.paste(pic, (38, 229))
put(d, 265, 478, "本村长辈免预约", 46, INK)
put(d, 265, 547, "夜间十点后静音", 34, GREEN)
put(d, 265, 613, "All neighbors welcome", 24, INK)
put(d, 265, 670, "龙坞里　·　新老村民合办", 24, RED)
save(im, "poster_after")
im, d = base(640, 740)
outline(d, 640, 740)
put(d, 320, 71, "龙坞里 · 龙坞泉水厂旧址", 24, GREEN)
put(d, 320, 160, "新老村民", 62, INK)
put(d, 320, 249, "共居公约", 71, INK)
for i, (n, t) in enumerate(
    [
        ("一", "二十二点　露台静音"),
        ("二", "长辈免约　预留席位"),
        ("三", "志愿服务　善美积分"),
    ]
):
    y = 352 + i * 80
    put(d, 64, y, n, 30, RED)
    put(d, 332, y, t, 39, INK)
    d.line((56, y + 37, 587, y + 37), fill="#b9a384", width=2)
put(d, 320, 652, "龙坞里青年社 · 秋", 24, GREEN)
save(im, "covenant")
for firm, day, who, lines, name in [
    (False, "周三晚", "老师傅开课", ["老蒋　传统榫卯", "丽萍　六角竹编"], "wednesday"),
    (
        False,
        "周五晚",
        "新村民开课",
        ["手机摄影 · 电商对账", "英语迎客日常用语"],
        "friday",
    ),
]:
    im, d = base(440, 496, "#334f48")
    d.rectangle((11, 11, 428, 484), outline="#b2b399", width=2)
    put(d, 220, 53, "青山学堂　双向夜校", 22, "#e7deb7")
    put(d, 220, 135, day, 66, "#f4e6bc")
    d.line((33, 196, 407, 196), fill="#bfbf9c", width=2)
    put(d, 220, 248, who, 36, "#e3d399")
    put(d, 220, 328, lines[0], 31, "#f1eddc")
    put(d, 220, 398, lines[1], 31, "#f1eddc")
    save(im, name)
im, d = base(716, 516)
outline(d, 716, 516)
d.rectangle((22, 22, 693, 493), outline=RED, width=2)
put(d, 358, 71, "余杭绿水未来乡村发展有限公司", 29, GREEN)
put(d, 358, 158, "聘　书", 78, RED)
put(d, 358, 268, "兹聘林经理为乡村职业经理人", 38, INK)
put(d, 358, 339, "统筹集体物业、研学排期与文创运营", 24, INK)
put(d, 358, 401, "村集体与善水基金按章程分红", 23, GREEN)
put(d, 558, 456, "二〇二四年秋", 21, RED)
save(im, "appointment")
im, d = base(496, 356)
outline(d, 496, 356)
put(d, 248, 50, "村务排期簿", 43, RED)
for i, s in enumerate(
    ["九月　研学团　场地", "市集　摊位簿　租约", "闲置物业　钥匙待交"]
):
    put(d, 248, 135 + i * 64, s, 29, INK)
    d.line((40, 165 + i * 64, 456, 165 + i * 64), fill="#b7a78c", width=2)
save(im, "ledger")
im, d = base(1024, 128, "#d5c09a")
for i, s in enumerate(["春笋炒咸肉", "桂花蜂蜜糕", "窑炉酸种面包", "龙坞冷萃茶"]):
    left = i * 256
    d.rectangle((left + 5, 8, left + 249, 120), outline="#98764c", width=2)
    put(d, left + 128, 65, s, 32, INK)
save(im, "dish_cards")
