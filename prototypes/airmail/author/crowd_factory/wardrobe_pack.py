"""Pack N wardrobe sets (8 outfits per set, 512x512 tiles with 2px gutters) into street_wardrobe.jpg.

Each set adds 1024px of height (2048 x 1024*N). Harbour's crowd shaders read textureSize(wardrobe, 0).y / 1024
automatically, so adding new NB3 citizen sets needs zero shader or mesh UV edits.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import numpy as np
from PIL import Image

FIGURES = ["d2m", "d4", "cafe_w2", "d5c", "d6", "el1", "cafe_w5", "d4b"]
ROOT = Path(__file__).resolve().parents[4]
UNITY_FIGURES = ROOT / "unity/Assets/Suborned/People/Figures"


def _find_original_albedo(name: str) -> Path:
    tdir = UNITY_FIGURES / name / "Textures"
    for pat in (f"{name}_body_2048_albedo.jpg", f"{name}_body_1024_albedo.jpg", f"{name}_body_512_albedo.jpg"):
        p = tdir / pat
        if p.is_file():
            return p
    raise FileNotFoundError(f"No original albedo found for {name} in {tdir}")


def _find_set_tile(set_dir: Path, name: str) -> Path:
    for pat in (f"{name}_v2.jpg", f"{name}_v2.png", f"{name}_nb3_albedo.jpg", f"{name}_nb3_albedo.png", f"{name}.jpg", f"{name}.png"):
        p = set_dir / pat
        if p.is_file():
            return p
    return _find_original_albedo(name)


def pack_wardrobe(set_dirs: list[Path | None], out_path: Path, quality: int = 91) -> dict:
    """Pack a list of wardrobe sets (None = original Unity albedos) into a stacked 2048 x (1024*N) JPEG."""
    n_sets = len(set_dirs)
    atlas = Image.new("RGB", (2048, 1024 * n_sets))
    manifest = {"sets": n_sets, "width": 2048, "height": 1024 * n_sets, "figures": FIGURES, "sources": []}

    for set_idx, sdir in enumerate(set_dirs):
        y_base = set_idx * 1024
        set_sources = {}
        for i, name in enumerate(FIGURES):
            col, row = i % 4, i // 4
            src = _find_original_albedo(name) if sdir is None else _find_set_tile(sdir, name)
            set_sources[name] = str(src)
            img = Image.open(src).convert("RGB").resize((508, 508), Image.Resampling.LANCZOS)
            padded = Image.fromarray(np.pad(np.asarray(img), ((2, 2), (2, 2), (0, 0)), mode="edge"))
            atlas.paste(padded, (512 * col, y_base + 512 * row))
        manifest["sources"].append(set_sources)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    atlas.save(out_path, quality=quality, subsampling=0, optimize=True)
    print(f"Packed {n_sets} wardrobe sets ({n_sets * len(FIGURES)} citizens) -> {out_path} ({atlas.size[0]}x{atlas.size[1]}, {out_path.stat().st_size/1024:.0f} KB)")
    return manifest


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, required=True, help="Output street_wardrobe.jpg path")
    parser.add_argument("--sets", nargs="*", type=Path, default=[], help="Extra wardrobe directories to stack under originals")
    parser.add_argument("--no-originals", action="store_true", help="Omit Set 0 (original Unity albedos)")
    parser.add_argument("--manifest", type=Path, help="Optional JSON manifest path")
    args = parser.parse_args()

    set_list: list[Path | None] = ([] if args.no_originals else [None]) + list(args.sets)
    if not set_list:
        parser.error("At least one wardrobe set is required")
    info = pack_wardrobe(set_list, args.out)
    if args.manifest:
        args.manifest.write_text(json.dumps(info, indent=2))


if __name__ == "__main__":
    main()
