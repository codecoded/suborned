"""Make the small set of Handover facts and lines a Scout can discover at the two starts."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return json.loads((ROOT / path).read_text())


def district(has_paintover=False):
    rules = read("contracts/rules/rulebook.json")
    mission = read("contracts/missions/handover/mission.json")
    brief = read("contracts/missions/handover/brief.json")
    text = read("contracts/missions/handover/text.json")
    cast = read("sim/data/handover.site.json")["cast"]
    people = read("sim/data/handover.people.json")
    roster = {p["id"]: p for p in people["people"]}
    roles = {r: roster[cast[r]["id"]] for r in ("waitress", "guard", "driver", "councillor")}

    # The wider free-roam district has its own population. Use the exact cast of the playable capstone.
    for r, p in roles.items():
        if p["name"] != cast[r]["name"] or p["need"] != cast[r]["need"]:
            raise ValueError(f"Handover role {r} and its people export disagree")
    for src, kind, dst in (("waitress", "lover", "guard"), ("guard", "regular", "waitress"),
                           ("driver", "workmate", "councillor")):
        if [kind, roles[dst]["id"]] not in roles[src]["ties"]:
            raise ValueError(f"missing Handover tie: {src} {kind} {dst}")
    partner = next(p for p in mission["listenPartners"] if p["role"] == "waitress")
    milena = next(p for p in roster.values() if p["name"] == partner["name"])
    def opening_stop(person):
        return next(stop for stop in person["stops"] if stop[1] <= 0 < stop[2])

    if (milena["work"] != roles["waitress"]["work"] or milena["job"] != partner["position"]
            or opening_stop(milena)[0] != opening_stop(roles["waitress"])[0]):
        raise ValueError("the café conversation needs its second server on the same shift")

    names = {role: p["name"] for role, p in roles.items()}
    first = {r: name.split()[0] for r, name in names.items()}
    names["milena"] = milena["name"]
    friend = milena["name"].split()[0]
    inez, guard = first["waitress"], first["guard"]
    driver, target = names["driver"].split()[-1], names["councillor"].split()[-1]
    speakers = {**first, "milena": friend, "driver": driver, "keeper": "Café keeper", "clerk": "Clerk"}
    scenes = {c["id"]: c for c in text["scenes"]["conversations"]["items"]}

    def overheard(verb, role, temperament=None):
        return next(s for s in text["scenes"]["items"] if s["kind"] == "overheard"
                    and s["verb"] == verb and s["about"] == role
                    and (temperament is None or s.get("temperament") == temperament))["variants"][0]["beats"]

    def excerpt(beats, indices):
        return [f'{speakers[beats[i]["speaker"]]} — “{beats[i]["line"]}”' for i in indices]

    def last_word(scene):
        return f'“{scenes[scene]["beats"][-1]["line"]}”'

    roof = read("prototypes/airmail/game/records/harbour_plan.json")
    precinct = read("prototypes/airmail/game/records/office_precinct.json")
    sites = {site["name"]: site["at"] for site in roof["sites"]}
    cafe_x, cafe_z = precinct["cafeDoor"]
    bay_x, bay_z = precinct["official"]
    viewpoints = {"gallery": sites["Exchange balcony"], "cafe": sites["Café door"],
                  "bay": {"x": bay_x, "z": bay_z + 3.2, "level": 0}}
    beats = {
        "terrace": {
            "watch": {
                "title": "The waitress’s round",
                "lines": ["The waitress works the tables, then returns to the café doorway.",
                          "From the doorway she can see the guard at Civic Records."],
                "fact": "Between tables the waitress returns to a clear view of the Records door.",
            },
            "distant": {
                "title": f"Someone calls for {inez}",
                "lines": excerpt(overheard("watch", "waitress"), [0, 1]),
                "fact": f"The café keeper calls her {inez}. The doorway is close enough to hear her speak quietly.",
            },
            "close": {
                "title": f"{friend} puts it together",
                "lines": excerpt(scenes["listen-inez"]["beats"], [0, 1, 6, 9, 10, 11, 13]),
                "fact": f"{inez} is three payments behind on her Bureau loan. She confides in {friend}. "
                        f"If the Office learns she is seeing {guard}, he loses his post.",
            },
        },
        "pickup": {
            "watch": {
                "title": "The official pickup",
                "lines": ["The driver stays with the official car outside Records.",
                          "At shift handover the councillor comes to this car."],
                "fact": f"Councillor {target} leaves Records in his own driver’s car.",
            },
            "close": {
                "title": "The late wages",
                "lines": excerpt(overheard("listen", "driver", roles["driver"]["temperament"]), [0, 1, 2, 3]),
                "fact": f"{driver} is still waiting on his wages. He will drive for someone who pays on time.",
            },
        },
    }
    values = rules["values"]
    # A new public question places the guard before the private Unity conversation names him.
    guard_question = "Has the guard at the District Office said something to you?"
    beats["terrace"]["distant"]["lines"].append(f'A café worker — “{guard_question}”')
    beats["terrace"]["tip"] = {
        "title": "Guard · District Office entrance",
        "lines": [f'“{guard_question}”'],
        "fact": f'“{guard_question}” The public entrance is on the Civic Records steps.',
    }
    driver_line = overheard("listen", "driver", roles["driver"]["temperament"])[1]["line"]
    beats["pickup"]["tip"] = {
        "title": "Driver · Official pickup", "lines": [f'“{driver_line}”'],
        "fact": f'At the official car, the driver said, “{driver_line}”',
    }
    full_stay = values[rules["summon"]["stay"].removeprefix("v:")]["v"]
    short_stay = values[rules["summon"]["pressed"]["stay"].removeprefix("v:")]["v"]

    def order(key, label, preview, title, result):
        return {"id": key, "label": label, "preview": preview, "result": {"title": title, "text": result}}

    orders = {
        "terrace": {
            "first": [
                order("help", "Clear her Bureau loan", f"The cell pays her arrears and keeps {guard}’s secret.",
                      f"{inez} will make the call", last_word("help-inez-2")),
                order("pressure", "Threaten to tell the Office",
                      f"No payment. {inez} will remember the Fixer’s face and warn {guard}.",
                      f"{inez} agrees under pressure",
                      f'“{scenes["pressure-inez"]["beats"][-2]["line"]}” She knows the Fixer’s face.'),
            ],
            "call": {
                "help": order("call", f"Ask {inez} to call {guard}", "A telephone call leaves a trace.",
                              f"{guard} leaves the Records door",
                              f"He comes across because {inez} asks him. He stays with her for {full_stay} seconds "
                              f"before walking back. {inez} can warn the cell if the rivals move on the getaway."),
                "pressure": order("call", f"Ask {inez} to call {guard}", "A telephone call leaves a trace.",
                                  f"{inez} warns {guard}",
                                  f'“{scenes["call-inez-pressure"]["street"][0]["beats"][0]["line"]}” '
                                  f"He stays only {short_stay} seconds, then runs back to the Records door."),
            },
        },
        "pickup": {"first": [
            order("help", "Cover the driver’s garage bill", "The cell covers his shortfall. He asks no names.",
                  "Pickup changed to the east yard",
                  f"{driver} will take Councillor {target} to the service bay when the chime sounds. "
                  f"He’ll wait with the engine running. “{scenes['help-driver']['beats'][-3]['line']}”"),
        ]},
    }
    return {
        "objective": brief["variants"][brief["pick"]]["short"],
        "cast": names, "beats": beats, "orders": orders,
        "connections": {
            "terrace": f'{names["guard"]} · Records door guard and {inez}’s secret lover.',
            "pickup": f'Councillor {names["councillor"]} · {driver} drives him to Security.',
        },
        "watch": {role: values[ref.removeprefix("v:")]["v"] for role, ref in rules["sight"]["watch"]["reach"].items()},
        "earshot": values["listen-reach-m"]["v"],
        "guardVisit": {"help": full_stay, "pressure": short_stay},
        "sight": {"reach": values["facing-reach-m"]["v"], "half": values["facing-half-m"]["v"]},
        "areaEarshot": 27,  # The study's balcony pickup carries public speech; private intel uses Unity's five metres.
        "sources": {"terrace": {"x": cafe_x, "y": 1.63, "z": cafe_z}, "pickup": {"x": bay_x, "y": 1.55, "z": bay_z}},
        "stations": {key: {"x": site["x"], "z": site["z"], "height": roof["heights"][site["level"]]}
                     for key, site in viewpoints.items()},
        "paintover": has_paintover,
    }
