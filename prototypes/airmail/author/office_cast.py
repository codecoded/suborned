"""Bake the civic shift from the same Harbour export and Handover cast used by the sim."""
import json
from pathlib import Path

root = Path(__file__).resolve().parents[3]
world = json.loads((root / "sim/Suborned.Sim/District/harbour.json").read_text())
site = json.loads((root / "sim/data/handover.site.json").read_text())
cast = {key: site["cast"][key] for key in ("waitress", "guard", "driver", "councillor")}
roster = {p["key"]: p for p in world["residents"]}
ids = {p["id"] for p in cast.values()}
pair = next(r for r in world["ties"] if r["kind"] == "workmate" and r["mutual"]
            and all(p.startswith("p-records-office-") and p not in ids for p in (r["a"], r["b"])))
for role, key in [("clerk", pair["a"]), ("porter", pair["b"])]:
    p = roster[key]
    cast[role] = {"id": key, "name": p["name"], "need": p["need"], "job": p["job"]}
ids.update((pair["a"], pair["b"]))
locals_ = [p for p in roster.values() if p["key"].startswith(("p-records-office-", "p-cafe-"))
           and p["key"] not in ids]
def timetable(p):
    return [{"from": s["from"], "doing": s["doing"], "place": s["place"]} for s in p["stops"]]
out = dict(graph=world["graph"], district=world["digest"], cast=cast, ties=[r for r in world["ties"] if r["a"] in ids
           and r["b"] in ids], shift=[dict(id=p["key"], name=p["name"], job=p["job"],
           stops=timetable(p)) for p in locals_])
dest = root / "prototypes/airmail/game/records/civic_shift.json"
dest.parent.mkdir(parents=True, exist_ok=True)
dest.write_text(json.dumps(out, ensure_ascii=False, separators=(",", ":")) + "\n")
