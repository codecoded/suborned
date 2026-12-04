"""Content rectangles in the 1024-square Harbour public art atlas, excluding gutters."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[4]
RECORDS = ROOT / "prototypes/airmail/game/records"
RECTS = {
    "train": (8, 8, 496, 136), "harbour": (520, 8, 496, 136),
    "lido": (8, 160, 496, 136), "soil": (648, 160, 368, 82),
    "blossom": (8, 312, 1008, 296),
    "register": (8, 624, 496, 90), "reel": (520, 624, 496, 90),
    "compass": (8, 730, 284, 284),
    "myrtle": (312, 732, 168, 74), "new_leaf": (502, 732, 168, 74),
    "stem": (694, 732, 64, 64), "petal": (782, 732, 76, 70),
}
COMPASS_AT = (-59.4,1.8)
# First clear walking legs from the surveyed slab. North on the casting is -Z.
LEGS = [("CAFÉ", (-65.7,-1.7)), ("TICKETS", (-53.,.05)), ("RECORDS", (-42.,2.15))]


def uv(name, u, v):
    x, y, w, h = RECTS[name]
    return (x + .5 + u * (w - 1)) / 1024, (y + .5 + v * (h - 1)) / 1024
