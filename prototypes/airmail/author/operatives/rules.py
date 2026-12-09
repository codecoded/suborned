"""Export the numeric Unity sheet used by the Godot Handover encounter."""
import json
from pathlib import Path

root = Path(__file__).resolve().parents[4]
book = json.loads((root / "contracts/rules/rulebook.json").read_text())["values"]
names = """aim-scout aim-fixer aim-tech aim-enforcer aim-rival aim-guard health-op health-enforcer health-rival health-guard health-civilian
draw-ticks holster-ticks aim-new-ticks point-blank-m sheet-range-point sheet-range-long
sheet-min sheet-max sheet-intake-ticks sheet-streak-misses sheet-streak-floor auto-holster-s
line-lapse-s crowd-scatter-m crowd-startle-ticks gunfire-trail gunfire-alert""".split()
names += [f"{weapon}-{field}" for weapon in ("pistol", "carbine")
          for field in ("max-m", "eff-m", "damage", "every-ticks")]
path = root / "prototypes/airmail/game/records/cell_rules.json"
path.write_text(json.dumps({k: book[k]["v"] for k in names}, indent=2) + "\n")
