"""Make the RGB material register used by the five individual survey engravings.

    uv run --with Pillow python tools/qingshan/field_atlas/home_paint.py

The cut-outs in game/assets/field_atlas/homes are the source illustrations. To
prepare a replacement original with real transparency, use --pack 3 art.png
(or 4) first. Masks are traced on the trimmed 384-pixel-wide image; RGB means
roof, plaster, wood. Unmarked material, e.g. brickwork, keeps its native wash.
"""
import argparse
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

HOME = Path(__file__).resolve().parents[3] / 'game/assets/field_atlas/homes'
RED, GREEN, BLUE, BARE = (255, 0, 0), (0, 255, 0), (0, 0, 255), (0, 0, 0)
# All three early dwellings share a surveyed print's eave and ridge alignment.
OLD_ROOF = [(0, 107), (67, 19), (76, 1), (95, 0), (105, 8), (312, 17),
            (326, 9), (342, 16), (344, 29), (383, 57), (379, 62),
            (337, 39), (283, 129), (276, 132), (9, 113)]


def box(draw, x, y, w, h, slant=0):
    draw.polygon([(x, y), (x+w, y+slant), (x+w, y+slant+h), (x, y+h)], fill=BLUE)


def early(draw, kind, height):
    draw.rectangle((0, 0, 384, height), fill=GREEN)
    # Stone plinth and doorstep retain their natural grain.
    y = 314 if kind == 2 else 215
    draw.polygon([(0, y-10), (280, y+15), (384, y-71), (384, height), (0, height)], fill=BARE)
    draw.polygon(OLD_ROOF, fill=RED)
    if kind < 2:
        box(draw, 49, 130, 39, 45, 3)
        box(draw, 116, 128, 58, 90, 4)
        box(draw, 201, 141, 53 if kind else 38, 46, 4)
    else:
        box(draw, 43, 118, 53, 45, 3)
        box(draw, 119, 110, 148, 92, 8)
        box(draw, 46, 227, 49, 46, 4)
        box(draw, 114, 227, 58, 89, 5)
        box(draw, 199, 238, 54, 48, 5)
        box(draw, 288, 269, 37, 63, -1)
        draw.polygon([(279, 261), (328, 256), (365, 226), (379, 224), (327, 267), (278, 269)], fill=RED)


def contemporary(draw, kind):
    if kind == 3:
        # Whitewashed main house, earthen side kitchen, and a stone yard wall.
        draw.polygon([(0, 59), (66, 7), (282, 4), (311, 48), (308, 142),
                      (240, 159), (94, 206), (4, 197)], fill=GREEN)
        draw.polygon([(0, 64), (52, 13), (55, 2), (67, 3), (71, 11), (267, 6),
                      (272, 1), (282, 0), (284, 9), (316, 47), (312, 53),
                      (280, 14), (240, 65)], fill=RED)
        draw.polygon([(245, 119), (292, 81), (380, 83), (384, 94), (377, 92),
                      (358, 122)], fill=RED)
        box(draw, 30, 75, 24, 29)
        box(draw, 82, 75, 25, 29)
        box(draw, 124, 68, 101, 53)
        box(draw, 36, 129, 36, 34)
        box(draw, 98, 133, 51, 55)
        box(draw, 273, 131, 25, 26)
        # Keep yard stones, limewash, small garden and quilt in the original drawing.
        draw.polygon([(0, 168), (99, 168), (99, 195), (147, 195), (152, 168),
                      (200, 160), (200, 189), (216, 157), (244, 137),
                      (384, 115), (384, 148), (312, 189), (312, 222), (0, 222)], fill=BARE)
        draw.polygon([(160, 98), (190, 98), (188, 118), (159, 118)], fill=BARE)
    else:
        # The rendered 3-storey type has a limewashed long wing and a brick end
        # bay. Keep concrete floor bands and the brick's own ochre half-tones.
        draw.polygon([(8, 66), (238, 73), (238, 298), (8, 285)], fill=GREEN)
        draw.polygon([(308, 64), (340, 10), (379, 49), (312, 78)], fill=GREEN)
        draw.polygon([(0, 71), (50, 7), (51, 1), (61, 0), (68, 6), (248, 13),
                      (252, 5), (322, 5), (337, 0), (344, 2), (347, 8), (384, 47),
                      (379, 50), (340, 12), (308, 66), (239, 65), (239, 85), (5, 77)], fill=RED)
        for y, h in [(81, 38), (145, 44), (215, 54)]:
            for x, width, dy in [(29, 56, 0), (120, 42, 5), (193, 35, 8)]:
                box(draw, x, y + dy, width, h, 2)
        box(draw, 117, 219, 44, 64, 1)
        for y, h in [(84, 43), (155, 43), (227, 45)]:
            box(draw, 262, y, 22, h, 1)
            box(draw, 351, y-13, 6, h-13, -2)
        for y in [132, 198]:
            draw.polygon([(7, y), (240, y+10), (240, y+17), (7, y+7)], fill=BARE)


def pack(kind, path):
    with Image.open(path) as source:
        rgba = source.convert('RGBA')
        bounds = rgba.getchannel('A').point(lambda a: 255 if a >= 20 else 0).getbbox()
        if bounds is None or rgba.getchannel('A').getextrema()[0] == 255:
            raise ValueError('The original needs a transparent background')
        cropped = rgba.crop(bounds)
        cropped.thumbnail((640, 640), Image.Resampling.LANCZOS)
        cropped.save(HOME / f'{kind}.webp', lossless=True, method=6, exact=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--pack', nargs=2, metavar=('KIND', 'ORIGINAL'))
    args = parser.parse_args()
    if args.pack:
        kind, path = args.pack
        if kind not in ('3', '4'):
            parser.error('Only contemporary prints 3 and 4 can be replaced')
        pack(kind, path)
        return
    grid = Image.new('RGB', (5 * 384, 384))
    for kind in range(5):
        with Image.open(HOME / f'{kind}.webp') as src:
            height = round(src.height * 384 / src.width)
        page = Image.new('RGB', (384, height), BARE)
        draw = ImageDraw.Draw(page)
        if kind < 3:
            early(draw, kind, height)
        else:
            contemporary(draw, kind)
        tile = page.filter(ImageFilter.GaussianBlur(.65)).resize((384, 384), Image.Resampling.BILINEAR)
        grid.paste(tile, (384 * kind, 0))
    grid.save(HOME / 'materials.png', optimize=True)


if __name__ == '__main__':
    main()
