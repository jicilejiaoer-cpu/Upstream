"""Bake the local carpenter's working and opening-day performances, his witness and guest."""

from pathlib import Path
import sys

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / "tools/qingshan/common"))
from npc_builder import build_npc, parse_palette

ASSETS = Path(__file__).resolve().parents[1] / "assets"
for name, base, jacket, trousers, hair, pose in [
    (
        "jiang",
        "male_elder",
        "493824,826c4d,af9a77",
        "282b28,494b45,85877c",
        "575956,868881,bcbdb6",
        "seated",
    ),
    (
        "jiang_open",
        "male_elder",
        "26383c,50666b,889493",
        "282c2b,494c48,85877c",
        "575956,868881,bcbdb6",
        "standing",
    ),
    (
        "zhang",
        "male_work",
        "343e41,59696e,9da5a4",
        "222828,4d5351,7e8582",
        "1d1c1a,383732,69675e",
        "standing",
    ),
    (
        "kangbo",
        "male_elder",
        "3e352e,69584c,a2957f",
        "292725,504e46,7a7768",
        "535557,969391,dad3c4",
        "standing",
    ),
]:
    build_npc(
        base,
        name,
        ASSETS / (name + ".glb"),
        ASSETS / "jiang_avatar.webp" if name == "jiang" else None,
        parse_palette(jacket),
        parse_palette(trousers),
        parse_palette(hair),
        pose,
    )
