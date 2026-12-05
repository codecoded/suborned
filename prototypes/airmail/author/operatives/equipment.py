"""Carry the Unity-equipped mesh and its native animation takes across on the same skin."""
import bpy

TAKES = {"draw":"draw","aim":"aim_armed","fire":"fire_armed","holster":"holster",
         "walk_armed":"walk_armed","down":"death"}

def bind(role, rig, objects, textures):
    kind = "carbine" if role == "enforcer" else "pistol"
    prop = next(o for o in objects if o.type == "MESH" and kind in o.name.lower() and o.find_armature() == rig)
    prop.name = "CellWeapon"
    if prop.data.shape_keys: prop.shape_key_clear()
    mat = bpy.data.materials.new("Cell equipment")
    mat.use_nodes = True
    shader = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    source = next(p for p in textures.glob(role+"_"+kind+"_albedo.*") if p.suffix in (".jpg",".png"))
    tex = bpy.data.images.load(str(source))
    tex.scale(512,512)
    tex.name = "equipment_colour"
    tex.pack()
    node = mat.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = tex
    mat.node_tree.links.new(node.outputs["Color"],shader.inputs["Base Color"])
    prop.data.materials.clear()
    prop.data.materials.append(mat)
    for p in prop.data.polygons: p.material_index = 0
    for clip,take in TAKES.items():
        act = next(a for a in bpy.data.actions if a.name.split("|")[-1]=="take_"+take)
        track = rig.animation_data.nla_tracks.new()
        track.name = clip
        track.strips.new(clip,1,act)
        track.mute = True
    return prop
