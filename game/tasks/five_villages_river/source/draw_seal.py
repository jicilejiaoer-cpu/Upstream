"""Print the two lines of the final communal seal, the notice on the hall, and the map badge."""

from PIL import Image, ImageDraw, ImageFont
from pathlib import Path
import random

OUT = Path(__file__).resolve().parents[1] / "assets"
ROOT = Path(__file__).resolve().parents[4]
font_file = ROOT / "game/assets/fonts/village_print.otf"


def font(px):
    return ImageFont.truetype(str(font_file), px)


rng = random.Random(132035)
art = Image.new("RGBA", (600, 356))
d = ImageDraw.Draw(art)
red = (137, 52, 38, 255)
d.rounded_rectangle((10, 10, 589, 345), 18, outline=red, width=14)
d.rounded_rectangle((29, 29, 571, 327), 9, outline=red, width=3)
for j, line in enumerate(["五村同饮", "青山长流"]):
    for i, c in enumerate(line):
        d.text(
            (97 + 136 * i, 106 + j * 141),
            c,
            font=font(125),
            fill=red,
            anchor="mm",
            stroke_width=1,
            stroke_fill=red,
        )
for i in range(8500):
    x = rng.randrange(600)
    y = rng.randrange(356)
    if art.getpixel((x, y))[3] and rng.random() < 0.65:
        d.point((x, y), fill=(0, 0, 0, 0))
art.save(OUT / "collective_imprint.webp", lossless=True)
im = Image.new("RGBA", (640, 640))
d = ImageDraw.Draw(im)
d.ellipse((8, 8, 631, 631), fill="#ded0aa", outline="#4e4530", width=10)
d.ellipse((22, 22, 617, 617), outline="#88734b", width=3)
for i in range(4900):
    x, y = rng.randrange(640), rng.randrange(640)
    if (x - 320) ** 2 + (y - 320) ** 2 < 285**2:
        d.point((x, y), fill=rng.choice(["#c6b58b", "#d7c99e", "#eee3c1"]))
d.text((320, 147), "黄 湖 流 域", font=font(40), anchor="mm", fill="#65583b")
im.alpha_composite(art.resize((473, 281)), (84, 194))
d.text((320, 514), "善水基金  ·  2.0", font=font(31), anchor="mm", fill="#65583b")
im.resize((320, 320), Image.Resampling.LANCZOS).save(
    OUT / "portraits/shanshui_v2_avatar.webp", quality=92
)
