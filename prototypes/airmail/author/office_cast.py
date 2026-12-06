"""Bake the civic shift from the same Harbour export and Handover cast used by the sim."""
import json
from pathlib import Path

root = Path(__file__).resolve().parents[3]
world = json.loads((root / "sim/Suborned.Sim/District/harbour.json").read_text())
site = json.loads((root / "sim/data/handover.site.json").read_text())
people = json.loads((root / "sim/data/handover.people.json").read_text())["people"]
text = json.loads((root / "contracts/missions/handover/text.json").read_text())
rules = json.loads((root / "contracts/rules/rulebook.json").read_text())["values"]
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

# These entries appear after a completed observation. Take the exchange
# and cast from the same Handover as Unity, including its matching temperament.
cafe_scene = next(s for s in text["scenes"]["conversations"]["items"]
                  if s["id"] == "listen-inez" and s["when"]["temperament"] == cast["waitress"]["temperament"])
driver_scene = next(s for s in text["scenes"]["items"]
                    if s.get("verb") == "listen" and s.get("about") == "driver"
                    and s.get("temperament") == cast["driver"]["temperament"])
driver_exchange = driver_scene["variants"][0]["beats"]
# Short excerpts from the café conversation keep the spoken sources distinct
# from what the Scout writes down afterwards. Fail the bake on a stale excerpt.
def excerpt(scene, speaker, line):
    if not any(b["speaker"] == speaker and line in b["line"] for b in scene["beats"]):
        raise ValueError(f"{speaker}'s line missing in {scene['id']}: {line}")
    return dict(speaker=speaker, line=line)

cafe_exchange = [
    excerpt(cafe_scene, "waitress", "Another letter came from the Bureau today, and I'm three payments behind now."),
    excerpt(cafe_scene, "milena", "You'd be up the moment the guard on the Office door looked this way."),
    excerpt(cafe_scene, "waitress", "Has Arthur said something to you?"),
    excerpt(cafe_scene, "milena", "He's never said a word to me. You've just told me his name yourself, love."),
    excerpt(cafe_scene, "waitress", "If the Office hears of it, he'll lose his post, and I'll lose him."),
    excerpt(cafe_scene, "milena", "Then it stays between us."),
]
# The café script names its second voice. The pickup script calls its second
# voice "Clerk". Cast a Records clerk who is actually working at shift start.
milena = next(p for p in locals_ if p["name"] == "Milena Rask" and p["job"] == "server")
def working_at_records(p):
    duty = max((s for s in p["stops"] if s["from"] <= 17 * 60 + 24), key=lambda s: s["from"])
    return duty["doing"] == "work" and duty["place"] == "Office entrance"

pickup_clerk = next(p for p in locals_ if p["key"].startswith("p-records-office-")
                    and p["job"] == "clerk" and working_at_records(p))
scout_reads = {
    "guard": {"watch": text["targets"]["guard"]["watched"]},
    "waitress": {
        "partner": milena["key"],
        "watch": text["targets"]["waitress"]["watched"],
        "listen": (next(b["line"] for b in cafe_scene["beats"] if b["speaker"] == "scout")
                   + " Inez says he'd lose his post if the Office found out."),
        "exchange": cafe_exchange,
    },
    "driver": {
        "partner": pickup_clerk["key"],
        "watch": text["targets"]["driver"]["watched"],
        "listen": f'The paymaster is late again. {cast["driver"]["name"].split()[-1]} said “{driver_exchange[-1]["line"]}”',
        "exchange": driver_exchange,
    },
}
by_id = {p["id"]: p for p in people}
ties = [r for r in world["ties"] if r["a"] in ids and r["b"] in ids]
# The free-roam export reserves the four Handover actors for the mission.
# Validate each of the opening's social links against their full sim records.
for a, b, kind, mutual in [("waitress", "guard", "lover", True), ("guard", "waitress", "regular", False),
                            ("driver", "councillor", "workmate", True)]:
    origin, target = cast[a]["id"], cast[b]["id"]
    if [kind, target] not in by_id[origin]["ties"] or (mutual and [kind, origin] not in by_id[target]["ties"]):
        raise ValueError(f"Handover cast is missing its {kind} link between {a} and {b}")
    ties.append(dict(a=origin, b=target, kind=kind, mutual=mutual))
out = dict(graph=world["graph"], district=world["digest"], cast=cast, ties=ties, scout_reads=scout_reads,
           watch_seconds=rules["watch-s"]["v"],
           watch_reach=[rules[f"watch-reach-{agent}-m"]["v"] for agent in ("scout","fixer","tech","enforcer")],
           listen_reach=rules["listen-reach-m"]["v"], lover_stay=rules["lover-stay-s"]["v"],
           pressed_stay=rules["summon-pressed-stay-s"]["v"],
           shift=[dict(id=p["key"], name=p["name"], job=p["job"],
           stops=timetable(p)) for p in locals_])
dest = root / "prototypes/airmail/game/records/civic_shift.json"
dest.parent.mkdir(parents=True, exist_ok=True)
dest.write_text(json.dumps(out, ensure_ascii=False, separators=(",", ":")) + "\n")
