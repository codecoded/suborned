"""Different fit-outs from the same catalogue. Room origins match the existing mission interiors."""
from geometry import FinishMesh
from fixtures import module, counter


def dispatch(low):
    p=FinishMesh("DispatchFar" if low else "DispatchNear")
    # Inbound facing the door; the larger outward lockers stand at the opposite end.
    p.add(module("Pigeonholes",low),(2.08,1.29,.11),(1.65,1.42,1.12))
    p.add(module("StockDrawers",low),(2.08,.995,.13),(1.74,1.30,1.16))
    p.add(module("CaseShelves",low),(-1.97,1.12,.09),(1.63,1.36,1.05))
    lamps=[]
    for x in (-1.97,2.08):
        p.add(module("ShelfLamp",low),(x,2.92,.08),(1.96,1.,1.35))
        lamps.append((x,2.91,.23))
    desk=FinishMesh("Sorting counter");counter(desk,5.73,1.13,low)
    p.add(desk,(.05,.084,.705))
    p.add(module("DeskLamp",low),(1.70,1.132,.89))
    p.bake_lamp_fill(lamps)
    return p


def reading(low):
    p=FinishMesh("RecordsFar" if low else "RecordsNear")
    lamps=[]
    for x in (-3.18,-1.77,1.77,3.18):
        p.box((x,1.40,.12),(1.34,2.28,.24),"enamel")
        for i in range(5):
            p.add(module("StockDrawers",low),(x,.394+i*.36,.16),(.67,1.57,.92))
        p.add(module("ShelfLamp",low),(x,2.55,.11),(.79,1.,1.07))
        lamps.append((x,2.55,.23))
    for x in (-1.86,1.86):
        p.add(module("DeskLamp",low),(x,1.177,.69),(1.36,1.12,1.21))
    p.bake_lamp_fill(lamps)
    return p
