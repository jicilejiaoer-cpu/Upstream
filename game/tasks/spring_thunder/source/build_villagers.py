from pathlib import Path
import sys

sys.dont_write_bytecode = True
root = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(root / "tools/qingshan/common"))
import npc_builder as n

assets = root / "game/tasks/spring_thunder/assets"
profiles = [
    ("xiaolin", "male_work", "273b41,557584,9faeae", "171e25,394346,73807c", "191c19,35332e,716b60"),
    ("kangbo", "male_elder", "3e352e,69584c,a2957f", "292725,504e46,7a7768", "535557,969391,dad3c4"),
    ("chen", "male_work", "454832,7b8564,b4b693", "33302a,5b5749,8b8576", "201c19,48423b,7b7466"),
    ("liping", "female_young", "58382f,986753,c69579", "222c32,46585a,839293", "181a19,35342e,69645a"),
    ("tea_farmer", "male_elder", "343e35,627969,9fa58a", "252d29,4c5a4d,818974", "535554,8d9085,cccaba"),
]
for name, base, jacket, trousers, hair in profiles:
    n.build_npc(
        base,
        name,
        assets / (name + ".glb"),
        assets / (name + "_avatar.webp") if name == "xiaolin" else None,
        n.parse_palette(jacket),
        n.parse_palette(trousers),
        n.parse_palette(hair),
    )
