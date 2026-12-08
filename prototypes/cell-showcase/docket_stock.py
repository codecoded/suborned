"""Stage the public dispatch study from the same cast, lens and finishes as Handover."""
import json
import shutil

import numpy as np
from PIL import Image
from motion.docket_hands import fit_hands


def dispatch_assets(source, game, project, copy, captures):
    destination=project/"docket"
    shutil.copytree(source/"docket",destination,ignore=shutil.ignore_patterns("*.uid"))
    for name in ("assets/c6.glb","assets/workers_d5.glb","assets/road.jpg","records/cafe_walnut.jpg","records/ui/jost-semibold.ttf",
                 "assets/sky_district.glb","horizon_surface.gdshader","records/tramworks_receiving.glb","records/tramworks.tres"):
        copy(name)
    # These two maps are for the far side of the yard. Keep their UV artwork and
    # channel layout, with a lighter import for the small motion showcase.
    for name in ("tramworks_colour.jpg","tramworks_finish.png"):
        path=project/"records"/name
        with Image.open(game/"records"/name) as original:
            small=original.copy()
        small.thumbnail((768,768),Image.Resampling.LANCZOS)
        small.save(path)
    plan=json.loads((game/"records/harbour_plan.json").read_text())
    (destination/"dispatch.json").write_text(json.dumps({k:plan[k] for k in ("opening","lens")}))
    with np.load(captures) as motion:
        (destination/"turn.json").write_text(json.dumps(motion["dispatch_turn"].tolist(),separators=(",",":")))
    (destination/"elbows.json").write_text("{}")
    fit_hands(project)
    with Image.open(game/"records/civic_finishes.jpg") as atlas:
        atlas.crop((4,4,atlas.width//4-4,atlas.height//4-4)).save(destination/"limestone.jpg",quality=91)
    # Cyril and Lukac use the very same workers_d5 skin in Handover. The driver's
    # petrol-blue service livery replaces the ochre cloth only, preserving folds,
    # stitched lines and the existing skin, boot leather, gloves and normals.
    with Image.open(game/"assets/workers_d5_workers_d5_body_512_albedo.jpg") as source_map:
        rgb=np.asarray(source_map.convert("RGB"),dtype=float)/255.
        hsv=np.asarray(source_map.convert("HSV"),dtype=float)/255.
    hue=hsv[:,:,0]*360.
    mix=(np.clip((hue-23.)/8.,0.,1.)*np.clip((61.-hue)/9.,0.,1.)
         *np.clip((hsv[:,:,1]-.25)/.14,0.,1.))[:,:,None]
    luma=rgb@np.array([.30,.58,.12])
    petrol=np.array([.04,.08,.12])+luma[:,:,None]*np.array([.29,.46,.55])
    Image.fromarray(np.uint8(np.clip(rgb*(1.-mix)+petrol*mix,0.,1.)*255.)).save(destination/"driver.jpg",quality=90)
