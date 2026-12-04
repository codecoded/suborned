"""Build reusable, metre-scale garden stock. Placements belong to the Harbour planting plan."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from roadkit.mesh import Part
from streets import bake
from trees import carob,coconut
from cascades import trough,basket


def build():
    parts=[Part(key) for key in ("Carob","Fork","TerraceCarob","Palm","FernTrough","JasmineTrough","Basket")]
    carob(parts[0],113);carob(parts[1],624);carob(parts[2],743,raised=True)
    coconut(parts[3])
    trough(parts[4],36);trough(parts[5],75);basket(parts[6])
    bake(parts)
    for p in parts: print(p.name,len(p.indices)//3)


if __name__=="__main__":
    build()
