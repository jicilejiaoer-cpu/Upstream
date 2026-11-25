"""Dye the separate cloth pieces and weather the cuffs on the MakeHuman atlases."""

from pathlib import Path
import sys
from PIL import Image, ImageDraw, ImageEnhance, ImageOps
from wardrobe import CAST


def dye(image, palette):
    return ImageOps.colorize(
        ImageOps.grayscale(image), palette[0], palette[2], mid=palette[1], midpoint=120
    )


def dye_garments(image, folder, role):
    # The trousers are a disconnected sewn garment with its own UV islands.
    # Resolve those faces from the mesh so a jacket cannot stain the trouser legs.
    vertices, uvs, faces = [], [], []
    for line in (folder / (role.coat + ".obj")).read_text().splitlines():
        words = line.split()
        if not words:
            continue
        if words[0] == "v":
            vertices.append(tuple(map(float, words[1:4])))
        elif words[0] == "vt":
            uvs.append(tuple(map(float, words[1:3])))
        elif words[0] == "f":
            faces.append(
                [tuple(int(i) - 1 for i in token.split("/")[:2]) for token in words[1:]]
            )
    neighbors = [set() for _ in vertices]
    for face in faces:
        ids = [i for i, uv in face]
        for i in ids:
            neighbors[i].update(ids)
    pants = {min(range(len(vertices)), key=lambda i: vertices[i][1])}
    todo = list(pants)
    while todo:
        extra = neighbors[todo.pop()] - pants
        pants.update(extra)
        todo.extend(extra)
    mask = Image.new("L", image.size)
    wear = Image.new("L", image.size)
    md, wd = ImageDraw.Draw(mask), ImageDraw.Draw(wear)
    for face in faces:
        xy = [
            (uvs[uv][0] * image.width, (1 - uvs[uv][1]) * image.height)
            for _, uv in face
        ]
        if face[0][0] in pants:
            md.polygon(xy, fill=255)
        if role.name in ("wang_kangyun", "villager_rep"):
            x, y, z = (
                sum(vertices[i][dim] for i, _ in face) / len(face) for dim in range(3)
            )
            rubbing = (
                max(0, 1 - abs(y + 6.85) / 0.72)
                if face[0][0] in pants
                else max(0, min(1, (abs(x) - 3.25) * 1.3))
            )
            wd.polygon(xy, fill=round(rubbing * 65))
    cloth = Image.composite(dye(image, role.trouser_dye), dye(image, role.dye), mask)
    return Image.composite(dye(cloth, ("#414747", "#989581", "#c6b89b")), cloth, wear)


def prepare(root):
    out = root / "prepared"
    out.mkdir(exist_ok=True)
    for role in CAST:
        assets = [
            ("skins", role.skin, 1024),
            ("clothes", role.coat, 1024),
            ("clothes", "shoes02", 384),
            ("eyes", "low-poly", 256),
            ("hair", role.hair, 512),
            ("eyebrows", "eyebrow001", 256),
        ]
        for kind, model, limit in assets:
            folder = root / kind / model
            texture = (
                root / "eyes/materials/brown_eye.png"
                if kind == "eyes"
                else next(
                    p
                    for p in sorted(folder.glob("*.png"))
                    if not any(
                        t in p.stem for t in ["_ao", "_normal", "_spec", "_bump"]
                    )
                )
            )
            im = Image.open(texture).convert("RGBA")
            im.thumbnail((limit, limit), Image.Resampling.LANCZOS)
            alpha = im.getchannel("A")
            if kind == "clothes":
                im = (
                    dye_garments(im, folder, role)
                    if model == role.coat
                    else dye(im, ("#252725", "#57584e", "#a29c83"))
                )
            elif kind in ["hair", "eyebrows"]:
                shades = (
                    ("#48483f", "#95968d", "#d5d4c6")
                    if role.name == "wang_kangyun" and kind == "hair"
                    else ("#221f1d", "#4a443c", "#8a8273")
                )
                im = dye(im, shades)
                im.putalpha(alpha)
            elif kind == "skins":
                im = ImageEnhance.Color(im.convert("RGB")).enhance(0.72)
            name = (
                role.name + "_skin"
                if kind == "skins"
                else role.name + "_" + kind + "_" + model
            )
            im.save(out / (name + ".png"), optimize=True)


if __name__ == "__main__":
    prepare(Path(sys.argv[1]))
