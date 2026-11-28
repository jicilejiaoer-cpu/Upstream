"""Paint the field monitoring tags, reservation desk, and cracked phone states."""

from pathlib import Path
import random, subprocess, shutil
from PIL import Image, ImageDraw, ImageFont, ImageOps, ImageEnhance
import qrcode

TASK = Path(__file__).resolve().parents[1]
OUT = TASK / "assets"
ASSETS = TASK.parents[1] / "assets"
font = ASSETS / "fonts/village_print.otf"
if shutil.which("fc-match"):
    font = Path(
        subprocess.check_output(
            ["fc-match", "-f", "%{file}", "serif:lang=zh-cn"], text=True
        )
    )


def f(n):
    return ImageFont.truetype(str(font), n)


def sign(file, size, bg, fg, title, sub, foot):
    w, h = size
    im = Image.new("RGB", size, bg)
    d = ImageDraw.Draw(im)
    d.rectangle((8, 8, w - 9, h - 9), outline=fg, width=3)
    d.text((w * 0.5, h * 0.24), title, anchor="mm", font=f(round(h * 0.17)), fill=fg)
    d.line((w * 0.08, h * 0.41, w * 0.92, h * 0.41), fill=fg, width=2)
    d.text((w * 0.5, h * 0.59), sub, anchor="mm", font=f(round(h * 0.15)), fill=fg)
    d.text((w * 0.5, h * 0.83), foot, anchor="mm", font=f(round(h * 0.1)), fill=fg)
    im.save(OUT / (file + ".webp"), quality=90)


sign(
    "protection_board",
    (890, 344),
    "#374e3e",
    "#f2e8c3",
    "石扶梯　穹宇萤栖息地",
    "湿润泥岸　请留步桩外",
    "龙坞水源地　·　青山自然学校监测",
)
sign(
    "habitat_survey",
    (610, 282),
    "#d4be8e",
    "#3e4839",
    "穹宇萤 · 幼虫样带",
    "潮湿苔藓泥岸",
    "样方 S-03　　履痕压塌",
)
sign(
    "lw_marker",
    (300, 306),
    "#ece4c9",
    "#375c55",
    "LW-N1",
    "库岸监测点",
    "水源地　夏季巡测",
)
sign(
    "booking_sign",
    (780, 220),
    "#36564b",
    "#ecdfb5",
    "石扶梯 · 预约入谷",
    "实名预约　分时限流",
    "青山访客中心",
)
sign(
    "closed_gate",
    (780, 220),
    "#a18e64",
    "#292e26",
    "石扶梯 · 步道入口",
    "野营下水　风险告知",
    "巡护点",
)


def phone(mode):
    w, h = 340, 616
    if mode == "off":
        im = Image.new("RGB", (w, h), "#263336")
    else:
        im = ImageOps.fit(
            Image.open(ASSETS / "textures/qingshan/ref-N02_08.webp").convert("RGB"),
            (w, h),
        )
        im = ImageEnhance.Brightness(im).enhance(0.78)
    d = ImageDraw.Draw(im)
    if mode != "off":
        d.rounded_rectangle((10, 19, 97, 55), radius=12, fill="#ad4541")
        d.text((54, 38), "直播", fill="white", font=f(21), anchor="mm")
        d.text((w - 15, 38), "1.2 万在线", anchor="rm", fill="white", font=f(20))
    if mode == "live":
        d.rectangle((0, 417, w, h), fill="#26453f")
        d.text((16, 461), "石扶梯野营", font=f(40), fill="#f3e5c1", anchor="lm")
        d.text((16, 522), "定位已分享", font=f(31), fill="white", anchor="lm")
        d.text((16, 576), "阿杰　·　盛夏直播", font=f(22), fill="#d8cdaa", anchor="lm")
    elif mode == "book":
        d.rounded_rectangle((15, 86, w - 15, h - 23), radius=20, fill="#ebe6cb")
        d.text((w / 2, 145), "实名预约入谷", font=f(32), fill="#294b40", anchor="mm")
        qr = qrcode.QRCode(box_size=5, border=2)
        qr.add_data("QINGSHAN/VISITOR/SHIFUTI")
        qr.make(fit=True)
        image = (
            qr.make_image(fill_color="#26473b", back_color="#ebe6cb")
            .convert("RGB")
            .resize((205, 205), Image.Resampling.NEAREST)
        )
        im.paste(image, (68, 198))
        d.text((w / 2, 447), "限流码已置顶", font=f(29), fill="#294b40", anchor="mm")
        d.text(
            (w / 2, 508), "暗夜影像导览 · 阿杰", font=f(20), fill="#5d5b45", anchor="mm"
        )
    # Multiple short hairline branches radiate from the fall-damaged upper glass corner.
    lines = [
        [(322, 118), (290, 150), (263, 180), (246, 203), (231, 215)],
        [(290, 150), (272, 145), (252, 153)],
        [(313, 134), (324, 172), (315, 198), (321, 233)],
        [(263, 180), (273, 207), (263, 235)],
        [(290, 150), (293, 107), (282, 90)],
    ]
    for line in lines:
        d.line(line, fill="#b9c3b7", width=2)
    im.save(OUT / ("phone_" + mode + ".webp"), quality=89)


for mode in ["live", "book", "off"]:
    phone(mode)
