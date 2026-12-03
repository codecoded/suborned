"""Pack Harbour glazing stock and its three named workrooms into one opaque atlas."""
from pathlib import Path
import sys
from PIL import Image, ImageOps

records = Path(__file__).resolve().parents[1] / "game/records"
source = Image.open(sys.argv[1]).convert("RGB")
old = Image.open(records / "occupied_storeys.jpg")
atlas = Image.new("RGB", old.size)
tile = (512, 192)
pad = 8


def origin(slot):
    return (slot % 4 * tile[0], slot // 4 * tile[1])


def paste_stock(image, slot):
    # Extend boundary texels for angled views and the first mip levels.
    w, h = tile
    body = image.resize((w - 2 * pad, h - 2 * pad), Image.Resampling.LANCZOS)
    patch = Image.new("RGB", tile)
    patch.paste(body, (pad, pad))
    for x, edge in [(0, 0), (w - pad, body.width - 1)]:
        patch.paste(body.crop((edge, 0, edge + 1, body.height)).resize((pad, body.height)), (x, pad))
    for y, edge in [(0, pad), (h - pad, h - pad - 1)]:
        patch.paste(patch.crop((0, edge, w, edge + 1)).resize((w, pad)), (0, y))
    atlas.paste(patch, origin(slot))


for slot in (0, 2, 4):
    x, y = origin(slot)
    atlas.paste(old.crop((x, y, x + tile[0], y + tile[1])), (x, y))
for i, slot in enumerate((3, 5, 6, 7)):
    w, h = source.width // 2, source.height // 2
    x, y = i % 2 * w, i // 2 * h
    # The material fits a single 2.7 m wide pane measured between its reveals.
    stock = source.crop((x + 4, y + 4, x + w - 4, y + h - 4))
    paste_stock(ImageOps.fit(stock, (500, 385), centering=(.5, .6)), slot)
# The quay capture stores sqrt(radiance)/2. Convert it to the same display
# colour as the other tiles here so the glass needs no second sampler/decode.
def display_channel(value):
    light = min(1.0, 4.0 * (value / 255.0) ** 2)
    srgb = 12.92 * light if light <= .0031308 else 1.055 * light ** (1/2.4) - .055
    return round(srgb * 255)


curve = [display_channel(value) for value in range(256)]
paste_stock(Image.open(records / "quay_reflection.jpg").convert("RGB").point(curve * 3), 1)
atlas.save(records / "facade_bays.jpg", quality=94, subsampling=0, optimize=True)
