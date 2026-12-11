"""Stitch 4 clay views into exact 16:9 sheets and inpaint projected UV crevices into final JPEGs."""
from __future__ import annotations

import argparse
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt


def stitch_clay(sheets_dir: Path, figures: list[str], pw: int = 512, ph: int = 1152) -> None:
    for fig in figures:
        sheet = Image.new("RGB", (pw * 4, ph))
        for i, v in enumerate(("front", "right", "back", "left")):
            sheet.paste(Image.open(sheets_dir / f"{fig}_clay_{v}.png").convert("RGB"), (i * pw, 0))
        out = sheets_dir / f"{fig}_clay_16x9.png"
        sheet.save(out)
        print(f"Stitched {out} ({sheet.size[0]}x{sheet.size[1]})")


def prep_painted(src: Path, out: Path, pw: int = 512, ph: int = 1152) -> None:
    im = Image.open(src).convert("RGB").resize((pw * 4, ph), Image.Resampling.LANCZOS)
    out.parent.mkdir(parents=True, exist_ok=True)
    im.save(out)


def inpaint_uv(proj_npz: Path, out_jpg: Path) -> None:
    d = np.load(proj_npz)
    rgb = d["rgb"].copy()
    valid = d["valid"]
    _, (ny, nx) = distance_transform_edt(~valid, return_indices=True)
    rgb[~valid] = rgb[ny[~valid], nx[~valid]]
    out_jpg.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(np.clip(rgb * 255.0, 0, 255).astype(np.uint8)).save(out_jpg, quality=94)
    print(f"Finalized {out_jpg} (direct coverage: {valid[d['cov']].mean()*100:.1f}%)")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="cmd", required=True)
    s1 = sub.add_parser("stitch")
    s1.add_argument("sheets_dir", type=Path)
    s1.add_argument("figures", nargs="+")
    s2 = sub.add_parser("prep")
    s2.add_argument("src", type=Path)
    s2.add_argument("out", type=Path)
    s3 = sub.add_parser("inpaint")
    s3.add_argument("proj_npz", type=Path)
    s3.add_argument("out_jpg", type=Path)
    args = parser.parse_args()
    if args.cmd == "stitch":
        stitch_clay(args.sheets_dir, args.figures)
    elif args.cmd == "prep":
        prep_painted(args.src, args.out)
    elif args.cmd == "inpaint":
        inpaint_uv(args.proj_npz, args.out_jpg)


if __name__ == "__main__":
    main()
