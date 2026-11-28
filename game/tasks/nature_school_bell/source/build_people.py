"""MakeHuman hm08 characters and the school advisor's map portrait."""

from pathlib import Path
import sys

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / "tools/qingshan/common"))
from npc_builder import build_npc, parse_palette

ASSETS = Path(__file__).resolve().parents[1] / "assets"
for name, base, coat, pants, hair in [
    ("principal", "female_young", "314b44,688172,a9ad87", "30342c,5a6052,949584", "191d19,443e31,726b54"),
    ("architect", "male_work", "3b474e,667d88,acb8b6", "272c29,4d5550,80857a", "211f1b,3e3a33,71695b"),
    ("guide", "female_young", "813f31,b8694d,e4a379", "253746,536a76,91a4a8", "1c211e,313b32,6a6e5c"),
    ("pupil", "male_work", "30576a,6695a2,acc5be", "364142,606d63,87938a", "1d211e,333c2f,72735b"),
    ("classmate", "female_young", "765b38,b49d64,d5c79b", "303d49,54697b,8c9ba1", "241d18,493d32,726956"),
]:
    build_npc(
        base,
        name,
        ASSETS / (name + ".glb"),
        ASSETS / "principal_avatar.webp" if name == "principal" else None,
        parse_palette(coat),
        parse_palette(pants),
        parse_palette(hair),
        "seated" if name in ("pupil", "classmate") else "standing",
    )

# The shared avatar cut drapes over both eyes from the courtyard's low camera.
sys.path.insert(0, str(Path(__file__).resolve().parent))
from tie_fringe import clear_brows

for short_hair in ("guide", "principal", "classmate"):
    clear_brows(ASSETS / (short_hair + ".glb"))
