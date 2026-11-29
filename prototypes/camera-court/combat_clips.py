"""Export the gameplay arm tracks already authored on each Suborned operative's FBX."""
import bpy
import json
import struct
import sys
import tempfile
from pathlib import Path

here = Path(__file__).resolve().parent
figures = here.parents[1] / "unity/Assets/Suborned/People/Figures"
takes = {"draw": "take_draw", "aim": "take_aim_armed", "shoot": "take_fire_armed"}
output = {}
with tempfile.TemporaryDirectory() as temp:
    for role in ("scout", "fixer", "tech", "enforcer"):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.fbx(filepath=str(figures / role / (role + ".fbx")))
        rig = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
        prop = "carbine" if role == "enforcer" else "pistol"
        carrier = next(o for o in bpy.context.scene.objects if o.type == "MESH" and prop in o.name.lower() and o.find_armature() == rig)
        rig.animation_data_clear()
        anim = rig.animation_data_create()
        for name, take in takes.items():
            action = next(a for a in bpy.data.actions if a.name.split("|")[-1] == take)
            track = anim.nla_tracks.new()
            track.name = name
            track.strips.new(name, 1, action)
        bpy.ops.object.select_all(action="DESELECT")
        rig.select_set(True)
        carrier.select_set(True)
        bpy.context.view_layer.objects.active = rig
        path = Path(temp) / (role + ".glb")
        bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True,
            export_materials="NONE", export_animation_mode="NLA_TRACKS", export_force_sampling=True,
            export_frame_step=3, export_morph=False)
        raw = path.read_bytes()
        n = struct.unpack_from("<I", raw, 12)[0]
        doc = json.loads(raw[20:20+n])
        buffer = raw[28+n:]
        def read(idx, width):
            ac = doc["accessors"][idx]
            view = doc["bufferViews"][ac["bufferView"]]
            offset = ac.get("byteOffset", 0) + view.get("byteOffset", 0)
            return [round(v, 5) for v in struct.unpack_from("<" + str(width*ac["count"])+"f", buffer, offset)]
        output[role] = {}
        for clip in doc["animations"]:
            tracks = {}
            for ch in clip["channels"]:
                target = ch["target"]
                bone = doc["nodes"][target["node"]]["name"]
                if target["path"] != "rotation" or not any(x in bone for x in ("UpperArm","LowerArm","Hand","Shoulder","Chest","Spine","Neck")) or "Finger" in bone:
                    continue
                sampler = clip["samplers"][ch["sampler"]]
                tracks[bone] = [read(sampler["input"],1),read(sampler["output"],4)]
            if tracks and clip["name"] in takes:
                output[role][clip["name"]] = tracks
        assert set(output[role]) == set(takes), (role, output[role].keys(), [a["name"] for a in doc["animations"]])
        # Convert the original prop into the hand socket's local coordinates using its exported inverse bind.
        skin = doc["skins"][0]
        hand = next(i for i, n in enumerate(skin["joints"]) if doc["nodes"][n]["name"] == "RightHand")
        matrix = read(skin["inverseBindMatrices"], 16)[16*hand:16*hand+16]
        primitive = doc["meshes"][0]["primitives"][0]
        vertices = read(primitive["attributes"]["POSITION"], 3)
        local = []
        for i in range(0,len(vertices),3):
            x,y,z = vertices[i:i+3]
            local.extend(round(matrix[j]*x+matrix[4+j]*y+matrix[8+j]*z+matrix[12+j],5) for j in range(3))
        ac = doc["accessors"][primitive["indices"]]
        view = doc["bufferViews"][ac["bufferView"]]
        kind = {5121:"B",5123:"H",5125:"I"}[ac["componentType"]]
        indices = struct.unpack_from("<"+str(ac["count"])+kind,buffer,view.get("byteOffset",0)+ac.get("byteOffset",0))
        output[role]["prop"] = {"xyz":local,"indices":indices}
(here / "src/combat-clips.json").write_text(json.dumps(output,separators=(",",":"))+"\n")
