"""Bake painted and incised architectural lettering. Requires Pillow and a CJK font."""
import argparse
import random
from struct import iter_unpack
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

OUTPUT = Path(__file__).resolve().parents[2] / "game/assets/textures/old_qingshan"
SIGNS = [
    ("library", "东坞礼堂", (163, 157, 141), (116, 106, 91), True),
    ("school", "塔边小学", (167, 153, 127), (105, 68, 54), False),
    ("nature", "东坞小学", (169, 162, 136), (84, 87, 77), False),
    ("hall", "文化礼堂", (144, 76, 61), (218, 194, 143), False),
]


def bake(font_path):
    rng = random.Random(1973)
    font = ImageFont.truetype(font_path, 91)
    for site, label, ground, ink, relief in SIGNS:
        image = Image.new("RGB", (640, 144), ground)
        draw = ImageDraw.Draw(image)
        for i, char in enumerate(label):
            pos = (102 + i * 146, 68)
            if relief:
                draw.text((pos[0] + 2, pos[1] + 3), char, font=font, anchor="mm", fill=(196, 183, 161))
            draw.text(pos, char, font=font, anchor="mm", fill=ink)
        grains = []
        for rgb in iter_unpack("BBB", image.tobytes()):
            delta = rng.gauss(0, 10)
            if rng.random() < 0.12:
                rgb = ground
            grains.append(tuple(max(0, min(255, round(c + delta))) for c in rgb))
        image.putdata(grains)
        image.save(OUTPUT / f"{site}.png", optimize=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("font", help="Path to Noto Serif CJK SC Regular")
    bake(parser.parse_args().font)
