"""Rebuild the relief's local DEM excerpt from Mapzen Terrarium terrain tiles (Pillow)."""

from io import BytesIO
import json
from math import asinh, floor, pi, radians, tan
from pathlib import Path
from urllib.request import urlopen

from PIL import Image

# Broader than the game's original 5 km village guide, to include Huanghu's neighbours.
WEST, SOUTH, EAST, NORTH = 119.727, 30.425, 119.897, 30.533
WIDTH, DEPTH = 89, 65
ZOOM = 12
TILESET = "https://s3.amazonaws.com/elevation-tiles-prod/terrarium"
ORIGIN = Path(__file__).resolve().parent


def main():
    scale = 256 * 2**ZOOM
    tiles = {}

    def at(x, y):
        tile = (x // 256, y // 256)
        if tile not in tiles:
            url = f"{TILESET}/{ZOOM}/{tile[0]}/{tile[1]}.png"
            with urlopen(url, timeout=25) as response:
                tiles[tile] = Image.open(BytesIO(response.read())).convert("RGB")
        red, green, blue = tiles[tile].getpixel((x % 256, y % 256))
        return red * 256 + green + blue / 256 - 32768

    rows = []
    for j in range(DEPTH):
        latitude = NORTH - (NORTH - SOUTH) * j / (DEPTH - 1)
        v = (1 - asinh(tan(radians(latitude))) / pi) * scale / 2 - 0.5
        y, b = floor(v), v - floor(v)
        row = []
        for i in range(WIDTH):
            longitude = WEST + (EAST - WEST) * i / (WIDTH - 1)
            u = (longitude + 180) * scale / 360 - 0.5
            x, a = floor(u), u - floor(u)
            north = at(x, y) * (1 - a) + at(x + 1, y) * a
            south = at(x, y + 1) * (1 - a) + at(x + 1, y + 1) * a
            row.append(round(north * (1 - b) + south * b))
        rows.append(row)
    with (ORIGIN / "huanghu_dem.json").open("w") as out:
        out.write('{"bounds":' + json.dumps([WEST, SOUTH, EAST, NORTH]) + ',"rows":[\n')
        out.write(
            ",\n".join(json.dumps(row, separators=(",", ":")) for row in rows)
            + "\n]}\n"
        )
    print(f"Wrote {WIDTH} × {DEPTH} samples from {len(tiles)} Terrarium tiles.")


if __name__ == "__main__":
    main()
