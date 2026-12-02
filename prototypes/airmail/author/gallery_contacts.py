"""Bake short-range contact onto the underside of the Civic Records gallery."""
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter, maximum_filter, minimum_filter

from harbour_irradiance import hemisphere


def facade_chart(scene, width, eye, direction, first, along, span):
    # A depth channel limits each patch to the actual face seen while baking.
    y, x = np.mgrid[:256, :width]
    origins = np.column_stack(((x.ravel()+.5)*span/width, (y.ravel()+.5)*12/256, np.zeros(x.size))).astype("f")
    origins = origins[:, :1]*along + origins[:, 1:2]*[0., 1., 0.] + eye + first*along
    origins = origins.astype("f")
    direction = np.broadcast_to(direction, origins.shape).copy().astype("f")
    hit = scene.run(origins, direction, output=1)
    valid = (hit["primID"] >= 0) & (hit["tfar"] < 5.9)
    normals = hit["Ng"][valid].copy()
    normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-8)
    normals *= np.where(np.sum(normals*direction[valid], axis=1)>0, -1, 1)[:, None]
    points = origins[valid] + direction[valid]*hit["tfar"][valid, None] + normals*.024
    step = np.arange(48, dtype="f")+.5
    rays = hemisphere(step/48, step*2.39996323)
    result = np.zeros((len(origins), 3), dtype="f")
    shade = []
    for i in range(0, len(points), 3072):
        n = normals[i:i+3072]
        tangent = np.cross(n, np.where((abs(n[:, 1])<.90)[:, None], [0.,1.,0.], [0.,0.,1.])).astype("f")
        tangent /= np.maximum(np.linalg.norm(tangent, axis=1, keepdims=True), 1e-8)
        ray = tangent[:,None]*rays[:,:1]+n[:,None]*rays[:,1:2]+np.cross(n,tangent)[:,None]*rays[:,2:]
        distances = scene.run(np.repeat(points[i:i+len(n)], 48, axis=0), ray.reshape(-1,3), query="DISTANCE").reshape(-1,48)
        shade.append(np.stack([np.maximum(0,1-distances/.28).mean(1), np.maximum(0,1-distances/1.23).mean(1)], axis=-1))
    result[valid,:2] = np.concatenate(shade)
    result[:,2] = 1.
    result[valid,2] = hit["tfar"][valid]/6.
    chart = result.reshape(256, width, 3)
    # A single front projection cannot see the face behind a ledge. Retire its shadow
    # gently on both sides of a depth discontinuity, before mip filtering reaches across it.
    depth = chart[:,:,2]
    outline = maximum_filter(depth, 3)-minimum_filter(depth, 3) > .034
    distance = distance_transform_edt(~outline)
    weight = np.clip((distance-.4)/3.4, 0, 1)
    shade = gaussian_filter(chart[:,:,:2], (.85,.85,0))
    chart[:,:,:2] = shade * (weight*weight*(3-2*weight))[:,:,None]
    return chart


def bake_gallery_contacts(scene, destination):
    # Same world-space chart as gallery_contact.gdshaderinc. One texel covers 6.25 cm.
    width, height = 1024, 768
    z, x = np.mgrid[:height, :width]
    points = np.stack((-96+(x+.5)/16, np.full_like(x, 8.813, dtype=float), -32+(z+.5)/16), axis=-1)
    points = points.reshape(-1, 3).astype("f")
    rays = 56
    steps = np.arange(rays, dtype="f")+.5
    directions = hemisphere(steps/rays, steps*2.39996323)
    directions[:, 1] *= -1
    result = []
    for start in range(0, len(points), 4096):
        origins = points[start:start+4096]
        down = scene.run(np.repeat(origins, rays, axis=0), np.tile(directions, (len(origins), 1)),
                         query="DISTANCE").reshape(-1, rays)
        tight = np.maximum(0, 1-down/.26).mean(1)
        broad = np.maximum(0, 1-down/1.38).mean(1)
        # A wall under an open stairwell must not acquire an overhead shadow. Test the slab above.
        upward = np.tile(np.array([0, 1, 0], dtype="f"), (len(origins), 1))
        roof = scene.run(origins, upward, query="DISTANCE") < .10
        result.append(np.stack((tight, broad, roof), axis=-1))
    chart = np.concatenate(result).reshape(height, width, 3)
    chart = gaussian_filter(chart, sigma=(.65, .65, 0))
    # Four bays in the lower strip record the side returns visible along Exchange Gallery.
    front = facade_chart(scene, 640, np.array([0.,0.,-26.35]), [0.,0.,-1.], -75., np.array([1.,0.,0.]), 40.)
    sides = [facade_chart(scene, 96, np.array([eye,0.,0.]), [-1.,0.,0.], -32., np.array([0.,0.,1.]), 6.)
             for eye in (-61., -57.9, -53.85, -49.80)]
    atlas = np.vstack((chart, np.hstack([front,*sides])))
    Image.fromarray(np.uint8(np.rint(np.clip(atlas, 0, 1)*255))).save(destination, optimize=True)
