"""Paint the proposed contract and its post-veto impression. Run before build_contract.py."""

import argparse
from pathlib import Path
from random import Random
from PIL import Image, ImageDraw, ImageFont, ImageFilter

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("output", type=Path)
parser.add_argument(
    "--font",
    type=Path,
    default=Path(__file__).resolve().parents[3] / "assets/fonts/village_print.otf",
)
args = parser.parse_args()
args.output.mkdir(exist_ok=True, parents=True)
rng = Random(10)
page = Image.new("RGB", (800, 1024))
pixels = page.load()
for y in range(page.height):
    for x in range(page.width):
        wear = max(0, 8 - min(x, y, page.width - 1 - x, page.height - 1 - y)) / 3
        speck = round(rng.gauss(0, 2.3) - wear)
        pixels[x, y] = (238 + speck, 227 + speck, 196 + speck)
d = ImageDraw.Draw(page)
ink, muted, line = "#323b32", "#555e4c", "#8b8d71"


def write(x, y, text, size, color=ink, anchor="la"):
    d.text(
        (x, y),
        text,
        font=ImageFont.truetype(str(args.font), size),
        fill=color,
        anchor=anchor,
    )


d.rectangle((39, 36, 761, 987), outline=line, width=2)
d.line((67, 118, 733, 118), fill=muted, width=3)
write(69, 68, "龙坞水库　／　溪口项目", 25, muted)
write(729, 70, "送审本   10", 24, muted, "ra")
write(400, 143, "瀑布咖啡馆", 76, anchor="ma")
write(400, 254, "暨百顶水岸烧烤营地合同", 48, anchor="ma")
d.line((89, 355, 711, 355), fill=ink, width=2)
write(88, 398, "项目选址", 26, muted)
write(276, 390, "石扶梯溪口与库岸外缘", 36)
d.line((89, 465, 710, 465), fill=line)
write(88, 500, "拟建业态", 26, muted)
write(276, 494, "水岸咖啡馆、百顶营位", 36)
d.line((89, 572, 710, 572), fill=line)
write(88, 609, "租金条款", 26, muted)
write(276, 602, "经营方承诺年度保底租金", 32)
d.line((89, 678, 710, 678), fill=line)
write(88, 716, "村方审议", 26, muted)
write(91, 850, "水源地联席案", 26)
d.line((88, 913, 711, 913), fill=line)
write(89, 929, "石扶梯溪谷　／　生态审查留档", 22, muted)
write(717, 931, "01", 23, muted, "ra")
page.save(args.output / "proposal.webp", lossless=True, method=6)

# Two carved columns read top to bottom, right to left. Carving leaves the paper showing.
size = 294
mask = Image.new("L", (size, size), 0)
stamp = ImageDraw.Draw(mask)
stamp.rounded_rectangle((7, 7, size - 7, size - 7), radius=10, fill=232)
stamp.rounded_rectangle((15, 15, size - 15, size - 15), radius=7, outline=0, width=3)
font = ImageFont.truetype(str(args.font), 57)
for x, chars in [(207, "生态红线"), (88, "一票否决")]:
    for i, ch in enumerate(chars):
        stamp.text((x, 53 + i * 62), ch, font=font, anchor="mm", fill=0, stroke_width=1)
for _ in range(1150):
    x, y = rng.randrange(size), rng.randrange(size)
    stamp.line(
        (x, y, x + rng.choice((0, 1, 2)), y + rng.choice((0, 1))),
        fill=rng.choice((0, 70, 130)),
    )
mask = mask.rotate(-8, resample=Image.Resampling.BICUBIC, expand=True)
page.paste(Image.new("RGB", mask.size, "#a12e25"), (393, 643), mask)
page.save(args.output / "vetoed.webp", lossless=True, method=6)
