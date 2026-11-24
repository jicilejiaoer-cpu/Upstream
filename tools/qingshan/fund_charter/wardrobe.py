"""Silhouette, fabric and build shared by the texture and armature exporters."""

from dataclasses import dataclass


@dataclass(frozen=True)
class Role:
    name: str
    gender: str
    age: float
    height: float
    skin: str
    coat: str
    hair: str
    dye: tuple[str, str, str]
    trouser_dye: tuple[str, str, str]


CAST = (
    Role(
        "wang_kangyun",
        "male",
        0.75,
        1.66,
        "old_asian_male",
        "male_casualsuit05",
        "short02",
        ("#202b34", "#647382", "#b3b5ae"),
        ("#25292c", "#515552", "#8c8880"),
    ),
    Role(
        "fieldworker_npc",
        "male",
        0.08,
        1.74,
        "young_asian_male",
        "male_casualsuit05",
        "short02",
        ("#353b38", "#868773", "#d1c3a3"),
        ("#262e36", "#4d5f70", "#919f9e"),
    ),
    Role(
        "villager_rep",
        "male",
        0.56,
        1.71,
        "middleage_asian_male",
        "male_casualsuit03",
        "short02",
        ("#382d28", "#806958", "#c5ad92"),
        ("#35342e", "#656455", "#a7a28d"),
    ),
    Role(
        "trust_witness",
        "female",
        0.16,
        1.64,
        "young_asian_female",
        "male_casualsuit03",
        "bob01",
        ("#495658", "#94a4a0", "#e3e1cd"),
        ("#222b35", "#4b5961", "#939c9b"),
    ),
)
