"""School chalkboard and the guide's illustrated water comparison board, printed on paper."""

from PIL import Image, ImageDraw, ImageFont
from pathlib import Path
from random import Random
from math import cos, sin, tau

ROOT = Path(__file__).resolve().parents[4]
OUT = Path(__file__).resolve().parents[1] / "assets"


def font(s):
    return ImageFont.truetype(str(ROOT / "game/assets/fonts/village_print.otf"), s)


def draw_board(filename, right_year, right_label):
    img = Image.new("RGB", (900, 510), "#e7ddbd")
    d = ImageDraw.Draw(img)
    d.rectangle((12, 12, 886, 497), outline="#6f7559", width=3)
    d.text((38, 25), "从稻田到溪口", font=font(49), fill="#23362f")
    d.text((655, 49), "青山自然学校", font=font(26), fill="#4a5b47")
    d.line((36, 101, 862, 101), fill="#7c8267", width=2)
    for x, year, body, label in [
        (201, "2015", "LW-N1 北溪入库口", "留存水样"),
        (692, right_year, "深坝头桥田间湿地", right_label),
    ]:
        d.text((x, 134), year, anchor="mt", font=font(43), fill="#4c604b")
        d.text((x, 195), body, anchor="mt", font=font(23), fill="#475142")
        d.text((x, 244), label, anchor="mt", font=font(28), fill="#735b3b")
    d.line((322, 289, 568, 289), fill="#708274", width=3)
    for x in [350, 408, 469, 533]:
        d.polygon([(x, 284), (x + 13, 289), (x, 294)], fill="#708274")
    d.text((450, 320), "田沟 · 根系 · 溪流", font=font(27), anchor="mt", fill="#3d5949")
    d.text((450, 395), "水源观察记录", font=font(32), anchor="mt", fill="#39483d")
    img.save(OUT / filename, quality=91, method=6)


draw_board("water_record.webp", "2019", "今日尾水")
draw_board("water_record_prep.webp", "待测", "待取尾水")
r = Random(9)
img = Image.new("RGB", (780, 370))
img.putdata([(v + 1, v + 15, v + 7) for v in [r.randint(46, 54) for _ in range(780 * 370)]])
d = ImageDraw.Draw(img)
d.text((48, 38), "东坞小学", font=font(55), fill="#e2dfb5")
d.line((47, 117, 689, 117), fill="#899782", width=2)
d.text((53, 164), "今日值日", font=font(34), fill="#bfceb3")
d.text((307, 205), "放学记得关窗", font=font(37), fill="#9caa97")
img.save(OUT / "old_blackboard.webp", quality=90, method=6)

# The landmark artist's original yard swatch is embedded in the after-period GLB.
import io
import struct
import json

source = ROOT / "demos/qingshan-landmarks/模型/青山自然学校/青山自然学校.glb"
if source.exists():
    with source.open("rb") as file:
        file.seek(12)
        header_size = struct.unpack("<I", file.read(4))[0]
        file.read(4)
        model = json.loads(file.read(header_size))
        file.read(8)
        buffer = file.read()
    swatch = next(image for image in model["images"] if image["name"].startswith("lawn"))
    view = model["bufferViews"][swatch["bufferView"]]
    start = view.get("byteOffset", 0)
    Image.open(io.BytesIO(buffer[start : start + view["byteLength"]])).save(
        OUT / "courtyard_grass.webp", quality=93, method=6
    )
