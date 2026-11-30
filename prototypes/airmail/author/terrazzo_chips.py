"""Cast a repeating 1.28 m slab with pale marble, dark serpentine and amber glass chips."""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw


def cast(path):
    # Supersample the smallest grains so their area and colour survive the mip chain.
    size = 1024
    rng = np.random.default_rng(1952)
    slab = Image.new("RGB",(size,size),(127,128,127))
    draw = ImageDraw.Draw(slab)
    tints = [(191,191,177),(174,180,171),(163,154,136),(74,91,86),(107,118,111),(187,150,120)]
    for count,lo,hi in [(3600,.9,2.9),(880,2.7,6.2),(235,5.8,13.0),(39,12.,18.)]:
        for _ in range(count):
            cx,cy=rng.uniform(0,size,2)
            sides=int(rng.integers(4,8))
            angles=np.arange(sides)*2*np.pi/sides + rng.uniform(-.31,.31,sides)
            radius=rng.uniform(lo,hi)*rng.uniform(.66,1.10,sides)
            a=radius*np.cos(angles)
            b=radius*np.sin(angles)*rng.uniform(.38,.86)
            turn=rng.uniform(0,np.pi)
            x=cx+a*np.cos(turn)-b*np.sin(turn)
            y=cy+a*np.sin(turn)+b*np.cos(turn)
            tint=tints[rng.choice(len(tints),p=[.21,.25,.13,.15,.19,.07])]
            for ox in ([0,size] if x.min()<0 else ([0,-size] if x.max()>=size else [0])):
                for oy in ([0,size] if y.min()<0 else ([0,-size] if y.max()>=size else [0])):
                    draw.polygon(list(zip(x+ox,y+oy)), fill=tint)
    slab.resize((512,512),Image.Resampling.LANCZOS).save(path,quality=94,subsampling=0,optimize=True)


if __name__ == "__main__":
    cast(Path(__file__).resolve().parents[1]/"game/records/terrazzo_chips.jpg")
