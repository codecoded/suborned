"""Bake directional warm and sky irradiance, plus two local satin reflection probes."""
from pathlib import Path
import json
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
RECORDS = ROOT / "game/records"
PLAN = json.loads((RECORDS / "records_interior.json").read_text())

# Each fixture has a centre, flux, emitter radius and optional primary direction.
# Metres, at the displayed surface of the diffuser. Flux is relative to the desk lamp.
WARM = []
def practical(point, flux, radius, direction=None):
    WARM.append((point, flux, radius, direction))

practical((-.93, 2.02, -12.48), .70, .25)
practical((.24, 6.66, -14.33), .65, .25)
practical((0., 2.73, -14.37), .58, .28)
for x in (-1.92, 1.92):
    practical((x, 3.77, -9.58), 2.1, .36, (0., -1., 0.))
for x in (-2.73, 2.73):
    practical((x, 4.46, -11.65), 2.2, .38, (0., -1., 0.))
for x in (-2.48, 1.22):
    practical((x, 4.775, -13.12), 1.60, .28, (0., -1., 0.))
for x in (-2.06, 2.06):
    # Three samples across each long shade throw a wash down the drawer faces.
    for offset in (-.51, 0., .51):
        practical((x + offset, 3.14, -14.28), .42, .24, (0., -.88, -.48))
for z in (-14.36, -11.61):
    practical((3.13, 3.24, z), .78, .28)
for x in (-2.78, 1.47):
    practical((x, 8.22, -14.91), 1.95, .31, (0., -1., 0.))
for x in (-7.57, -4.26):
    practical((x, 5.65, -19.55), 1.15, .29)
for y in (2.92, 7.26):
    practical((-5.88, y - .38, -18.72), 1.5, .27, (0., -1., 0.))
for z in (-15.9, -19.8, -23.07):
    practical((-2.39, 11.20, z), .80, .25)

# These solids keep light on its own storey when the camera moves the visible
# shell. Thin doors and moving bodies continue to receive the live shadow pass.
SOLIDS = [
    ((-4.22, 4.86, -15.20), (3.95, 5.09, -12.45)),       # gallery slab
    ((-7.60, 2.71, -19.50), (-4.20, 2.90, -17.57)),      # return landings
    ((-7.60, 7.05, -19.50), (-4.20, 7.24, -17.57)),
    ((-7.60, 4.86, -14.46), (-4.20, 5.08, -12.42)),
    ((-4.20, 9.24, -22.25), (-2.20, 9.43, -12.42)),
    ((-2.15, 1.43, -12.70), (-.65, 1.56, -11.60)),       # reading table
    ((1.12, .75, -10.42), (3.10, 1.80, -9.57)),           # enquiry counter
    ((-.29, 5.09, -14.59), (3.46, 6.19, -14.06)),         # index counter
    ((-3.56, .75, -12.44), (-3.38, 5.56, -9.76)),         # west return
    ((-3.95, .75, -14.99), (3.96, 4.34, -14.78)),         # archive wall
    ((-4.25, 5.09, -15.40), (3.98, 8.19, -15.22)),
]

def norm(v):
    return np.sqrt(np.sum(v * v, axis=-1, keepdims=True))

def unit(v):
    return v / np.maximum(.000001, norm(v))

def segment_visibility(points, delta):
    safe = np.where(np.abs(delta) < 1.e-6, 1.e-6, delta)
    visible = np.ones(points.shape[:-1], dtype=bool)
    for low, high in SOLIDS:
        a = (np.asarray(low) - points) / safe
        b = (np.asarray(high) - points) / safe
        near = np.maximum(np.max(np.minimum(a, b), axis=-1), .018)
        far = np.minimum(np.min(np.maximum(a, b), axis=-1), .980)
        visible &= far < near
    # Retain a little scattered light around a shadowed edge within one voxel.
    return .12 + .88 * visible

def irradiance(points, sources, window=False):
    total = np.zeros(points.shape[:-1])
    moment = np.zeros_like(points)
    for origin, flux, radius, facing in sources:
        delta = np.asarray(origin) - points
        direction = unit(delta)
        gain = flux / (np.sum(delta * delta, axis=-1) + radius * radius)
        if facing is not None:
            cosine = np.maximum(0., np.sum(-direction * np.asarray(facing), axis=-1))
            gain *= cosine if window else .16 + .84 * cosine
        gain *= segment_visibility(points, delta)
        total += gain
        moment += direction * gain[..., None]
    # Store the first angular moment with its energy, using a common HDR scale
    # so interpolation between two neighbouring probes preserves its weight.
    divisor = (1.4 + total)[..., None]
    return np.concatenate((total[..., None] / divisor, .5 + .5 * moment / divisor), axis=-1)

def rectangle(samples, center, span, up, direction, luminance):
    side, vert = np.asarray(span), np.asarray(up)
    area = norm(np.cross(side, vert)).item()
    for a in range(3):
        for b in range(3):
            point = np.asarray(center) + side * ((a + .5) / 3 - .5) + vert * ((b + .5) / 3 - .5)
            samples.append((point, luminance * area / (9 * np.pi), .45, direction))

def windows():
    sky = []
    # The opening at the front sees the bright square under a shaded porch.
    rectangle(sky, (0., 2.61, PLAN["frontDoorZ"]), (5.20, 0., 0.), (0., 3.57, 0.), (0., 0., -1.), 2.75)
    rectangle(sky, (0., 8.10, -4.04), (6.80, 0., 0.), (0., 4.90, 0.), (0., 0., -1.), 4.25)
    z0, z1, y0, y1 = PLAN["westWindow"]
    rectangle(sky, (PLAN["westWallX"], (y1 + y0) / 2, (z1 + z0) / 2),
              (0., 0., z1 - z0), (0., y1 - y0, 0.), (1., 0., 0.), 4.8)
    rectangle(sky, (PLAN['westWallX'], 10.98, PLAN['staffDoorZ']),
              (0., 0., 1.23), (0., 1.23, 0.), (1., 0., 0.), 3.3)
    return sky

def colour8(linear):
    return (np.clip(linear, 0., 1.) * 255 + .5).astype(np.uint8)

# Local reflection stops against an actual wall. The enamel and lacquer receive
# the dark joinery, the opal bowls and the bright square in their own positions.
ROOMS = [
    ((0., 2.22, -11.20), (-3.44, .75, -14.76), (3.44, 4.88, -6.51)),
    ((-6.18, 5.20, -16.13), (-8.29, .75, -19.76), (-4.06, 11.83, -12.22)),
]

def reflection(direction, room):
    center, low, high = (np.asarray(v) for v in ROOMS[room])
    stop = np.where(direction >= 0, high, low)
    projection = (stop - center) / np.where(np.abs(direction) < .00001, .00001, direction)
    axis = np.argmin(projection, axis=-1)
    distance = np.min(projection, axis=-1)
    hit = center + direction * distance[..., None]
    x, y, z = hit.transpose(2, 0, 1)
    wall = axis != 1
    rgb = np.empty(hit.shape)
    rgb[:] = (.23, .181, .143)
    rgb[~wall] = (.37, .295, .239)
    rgb[(axis == 1) & (direction[..., 1] < 0.)] = (.23, .177, .138)
    if room == 0:
        front = (axis == 2) & (direction[..., 2] > 0.)
        clear = front & (np.abs(x) < 2.62) & (y > .96) & (y < 4.38)
        mullion = np.minimum.reduce([np.abs(np.abs(x) - 1.78), np.abs(x), np.abs(y - 1.78), np.abs(y - 3.68)])
        transmission = .22 + .78 * np.clip(mullion / .057, 0., 1.)
        sky = np.clip((y - 1.10) / 2.6, 0, 1)
        exterior = np.asarray((2.05, 1.65, 1.26)) + sky[..., None] * np.asarray((1.20, 1.85, 2.50))
        rgb[clear] = (exterior * transmission[..., None])[clear]
        rear = (axis == 2) & (direction[..., 2] < 0.) & (y < 3.35)
        rgb[rear] = (.13, .065, .037)
        rgb[wall & (y < 1.98) & ~front] = (.112, .068, .043)
        rgb[rear & (np.cos(x * 11.5) > .93) & (y > 1.4)] = (.49, .31, .124)
    else:
        z0, z1, y0, y1 = PLAN["westWindow"]
        window = (axis == 0) & (direction[..., 0] < 0.) & (z >= z0) & (z <= z1) & (y >= y0) & (y <= y1)
        bars = np.minimum(np.abs(np.sin((z - z0) / (z1 - z0) * 4 * np.pi)) * .148, np.abs(y - 5.09))
        transmission = .20 + .80 * np.clip(bars / .061, 0., 1.)
        upper = np.clip((y - y0) / (y1 - y0), 0., 1.)
        exterior = np.asarray((1.75, 1.68, 1.41)) + upper[..., None] * np.asarray((2.05, 2.70, 3.30))
        rgb[window] = (exterior * transmission[..., None])[window]
    for p, flux, radius, _ in WARM:
        location = np.asarray(p)
        if np.any(location < low - .04) or np.any(location > high + .08):
            continue
        offset = location - center
        along = np.sum(direction * offset, axis=-1)
        radial = np.sum((offset - direction * along[..., None]) ** 2, axis=-1)
        visible = (along > 0) & (along < distance + .24)
        rgb += (np.exp(-radial / (.62 * radius ** 2)) * visible)[..., None] * np.asarray((5.4, 3.7, 2.2))
    return rgb

def prefilter(room, spread):
    row, col = np.mgrid[0:128,0:128]
    phi, latitude = ((col + .5) / 128 - .5) * (2 * np.pi), (.5 - (row + .5) / 128) * np.pi
    direction = np.stack((np.sin(phi) * np.cos(latitude), np.sin(latitude), np.cos(phi) * np.cos(latitude)), axis=-1)
    tangent = np.stack((np.cos(phi), np.zeros_like(phi), -np.sin(phi)), axis=-1)
    across = np.cross(direction, tangent)
    rgb = np.zeros_like(direction)
    # Equal-probability taps in a circular Gaussian lobe on the sphere.
    count = 24
    for i in range(count):
        radius = spread * np.sqrt(-2 * np.log(1. - (i + .5) / count))
        angle = i * 2.399963229728653
        ray = unit(direction + radius * (np.cos(angle) * tangent + np.sin(angle) * across))
        rgb += reflection(ray, room)
    return colour8(np.sqrt(rgb / (count * 7.)))

def main():
    chart = np.ones((256, 512, 4), dtype=np.uint8) * 255
    j, i = np.mgrid[0:64, 0:32]
    x = -8.55 + np.clip((i - 1) / 29, 0., 1.) * 17.10
    z = -24.60 + np.clip((j - 1) / 61, 0., 1.) * 21.20
    pos = np.stack([np.stack((x, x * 0 + h, z), axis=-1) for h in range(16)])
    for column, data in enumerate((irradiance(pos, WARM), irradiance(pos, windows(), window=True))):
        for level in range(16):
            top, left = (level // 4) * 64, column * 128 + (level % 4) * 32
            chart[top:top+64,left:left+32] = colour8(data[level])
    for room in range(2):
        left = 256 + room * 128
        chart[:128,left:left+128,:3] = prefilter(room, .026)
        chart[128:,left:left+128,:3] = prefilter(room, .176)
    Image.fromarray(chart).save(RECORDS / "records_room_light.png", optimize=True)

if __name__ == "__main__":
    main()
