"""Generate a three-second wall take with an installed, verified HY-Motion Lite checkout."""
import argparse
from array import array
import ast
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import types
import numpy as np
from scipy.spatial.transform import Rotation


def child(node, key):
    return next(n for n in node.elems if n.id == key)


def write_curves(template, result, checkout, codecs, output):
    # Blender's binary codecs can run without launching Blender. Reuse the released rig's
    # existing 30 Hz curve layout and replace every animated axis, including fingers.
    module = types.ModuleType("motion_fbx")
    module.__path__ = [str(codecs)]
    sys.modules[module.__name__] = module
    from motion_fbx import parse_fbx, encode_bin
    tree, version = parse_fbx.parse(str(template))
    objects = {n.props[0]:n for n in child(tree,b"Objects").elems}
    links = [n.props for n in child(tree,b"Connections").elems if n.props[0] == b"OP"]
    targets = {a:(objects[b],prop) for _,a,b,prop in links
               if prop in (b"Lcl Rotation",b"Lcl Translation") and objects[b].id == b"Model"}
    # Use the same joint order and fixed-axis XYZ Euler convention as Tencent's exporter.
    exporter = checkout / "hymotion/utils/smplh2woodfbx.py"
    mapping = next(ast.literal_eval(n.value) for n in ast.parse(exporter.read_text()).body
                   if isinstance(n,ast.Assign) and any(getattr(t,"id",None)=="SMPLH_JOINT2NUM" for t in n.targets))
    with np.load(result,allow_pickle=False) as motion:
        poses = motion["poses"].reshape(len(motion["poses"]),-1,3)
        trans = motion["trans"] * 100.
    rotations = Rotation.from_rotvec(poses.reshape(-1,3)).as_euler("xyz",degrees=True).reshape(poses.shape)
    written = 0
    for _,curve_id,node_id,component in links:
        if node_id not in targets or objects[curve_id].id != b"AnimationCurve":
            continue
        node, prop = targets[node_id]
        name = node.props[1].split(b"\x00",1)[0].decode()
        axis = [b"d|X",b"d|Y",b"d|Z"].index(component)
        if prop == b"Lcl Rotation":
            values = rotations[:,mapping[name],axis]
        elif name == "Pelvis":
            defaults = next(c.props[-3:] for c in child(node,b"Properties70").elems if c.props[0] == prop)
            values = trans[:,axis] + defaults[axis]
        else:
            raise ValueError("Unexpected translation channel on "+name)
        curve = child(objects[curve_id],b"KeyValueFloat")
        if len(curve.props[0]) != len(values):
            raise ValueError("Use a template with the same frame count as the generated take.")
        curve.props[0] = array("f",values)
        written += 1
    if written != (len(mapping)+1)*3:
        raise ValueError(f"Incomplete HY motion, wrote {written} channels")
    writers = dict(zip("BCZYILFDRSilfdbc", ("bool","char","int8","int16","int32","int64","float32","float64",
                   "bytes","string","int32_array","int64_array","float32_array","float64_array","bool_array","byte_array")))
    def encode(node):
        new = encode_bin.FBXElem(node.id)
        for typ, value in zip(node.props_type,node.props):
            getattr(new,"add_"+writers[chr(typ)])(value)
        new.elems.extend(encode(c) for c in node.elems)
        return new
    encode_bin.write(str(output),encode(tree),version)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("checkout",type=Path)
    parser.add_argument("template",type=Path,help="The official 90-frame HY vault FBX")
    parser.add_argument("blender_codecs",type=Path,help="Blender's scripts/addons_core/io_scene_fbx folder")
    parser.add_argument("out",type=Path)
    args = parser.parse_args()
    checkout,template,codecs,out = [p.resolve() for p in (args.checkout,args.template,args.blender_codecs,args.out)]
    out.mkdir(exist_ok=True,parents=True)
    prompt = ("A woman runs forward to a wall, steps up the vertical face and catches the high ledge with "
              "both hands. She pulls her knees over the lip and finishes crouching on top.")
    os.chdir(checkout)
    sys.path.insert(0,str(checkout))
    os.environ["HF_HUB_OFFLINE"] = "1"
    os.environ["TOKENIZERS_PARALLELISM"] = "false"
    import torch
    from hymotion.utils.t2m_runtime import T2MRuntime
    from hymotion.pipeline.body_model import construct_smpl_data_dict
    torch.set_num_threads(8)
    model = Path("ckpts/tencent/HY-Motion-1.0-Lite")
    for p in (model/"latest.ckpt",model/"config.yml",Path("stats/Mean.npy")):
        if not p.is_file() or (p.suffix == ".npy" and p.read_bytes().startswith(b"version ")):
            raise FileNotFoundError(p)
    runtime=T2MRuntime(str(model/"config.yml"),str(model/"latest.ckpt"),force_cpu=True,disable_prompt_engineering=True)
    if runtime.skip_model_loading:
        raise RuntimeError("Trained model weights must be loaded.")
    with torch.inference_mode():
        output = runtime.pipelines[0].eval().generate(prompt,[17],3.,cfg_scale=5.)
        motion = construct_smpl_data_dict(output["rot6d"][0].clone(), output["transl"][0].clone())
    np.savez_compressed(out/"wall_000.npz", poses=motion["poses"], trans=motion["trans"])
    fbx=out/"motion.fbx"
    write_curves(template,out/"wall_000.npz",checkout,codecs,fbx)
    revision=subprocess.check_output(["git","rev-parse","HEAD"],cwd=checkout,text=True).strip()
    (out/"take.json").write_text(json.dumps({"model":"Tencent/HY-Motion-1.0-Lite","codeRevision":revision,"seed":17,
        "seconds":3., "guidance":5., "prompt":prompt,"sha256":hashlib.sha256(fbx.read_bytes()).hexdigest()},indent=2)+"\n")
    print(fbx)


if __name__ == "__main__":
    main()
