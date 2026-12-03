"""Survey the staged city into its visible street surfaces, including kerbs and individual treads.

uv run --with shapely python bake_receivers.py /path/to/staged-game
"""
from collections import defaultdict
import json
import math
from pathlib import Path
import subprocess
import sys
import tempfile

from shapely import box, constrained_delaunay_triangles, get_parts, set_precision, union_all
from shapely.geometry import Polygon

here=Path(__file__).resolve().parent
with tempfile.TemporaryDirectory() as tmp:
    survey=Path(tmp)/'triangles.json'
    subprocess.run(['bun','run','guard','godot','--headless','--path',sys.argv[1],'--script',
                    str(here/'bake_receivers.gd'),'--',str(survey)],check=True)
    source=json.loads(survey.read_text())

levels=defaultdict(list)
for row in source['faces']:
    if max(row[1::3])-min(row[1::3])>1:
        raise ValueError('A street receiver is sloped. Preserve its plane when adding it to the survey.')
    levels[row[1]].append(Polygon(list(zip(row[::3],row[2::3]))))

# Remove covered carriageways and overlapping terraces offline. Otherwise a pair
# of coplanar triangles darkens the same spot twice in the transparent batch.
area=union_all([box(*(round(v*1000) for v in bounds)) for bounds in source['areas']])
covered=Polygon()
patches=[]
cells=defaultdict(list)
for height,triangles in sorted(levels.items(),reverse=True):
    surface=set_precision(union_all(triangles),1).intersection(area)
    visible=surface.difference(covered).simplify(.55,preserve_topology=True)
    covered=covered.union(surface)
    for polygon in get_parts(visible):
        if polygon.geom_type!='Polygon' or polygon.area<10:continue
        pieces=[polygon] if polygon.equals(polygon.convex_hull) else get_parts(constrained_delaunay_triangles(polygon))
        for part in pieces:
            points=[(round(x),round(z)) for x,z in list(part.exterior.coords)[:-1]]
            if len(set(points))<3:continue
            index=len(patches)
            patches.append([height,*[v for p in points for v in p]])
            x0,z0,x1,z1=part.bounds
            for x in range(math.floor(x0/4000),math.floor(x1/4000)+1):
                for z in range(math.floor(z0/4000),math.floor(z1/4000)+1):
                    if part.intersects(box(x*4000,z*4000,(x+1)*4000,(z+1)*4000)):
                        cells[f'{x},{z}'].append(index)
out=here.parents[1]/'game/records/street_pavement.json'
out.write_text(json.dumps({'faces':patches,'cells':cells},separators=(',',':'))+'\n')
print(len(patches),'non-overlapping surfaces in',len(cells),'street cells')
