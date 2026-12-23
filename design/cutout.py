# /// script
# dependencies = ["pillow", "numpy"]
# ///
"""Cuts the theme sprites off their magenta backing and puts all the theme art in the asset catalog.
Usage: uv run design/cutout.py"""
import json, pathlib
import numpy as np
from PIL import Image

root = pathlib.Path(__file__).parent
art, assets = root / "out/themes", root.parent / "Sources/Assets.xcassets"

def save(image, name, kind, **options):
    folder = assets / f"{name}.imageset"
    folder.mkdir(exist_ok=True)
    image.save(folder / f"{name}.{kind}", **options)
    (folder / "Contents.json").write_text(json.dumps({"images": [{"filename": f"{name}.{kind}", "idiom": "universal"}],
                                                      "info": {"author": "xcode", "version": 1}}, indent=2) + "\n")

def cut(path, longest):
    rgb = np.asarray(Image.open(path).convert("RGB")).astype(float) / 255
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    # How magenta each pixel is: red and blue both above green.
    key = np.clip(np.minimum(r, b) - g, 0, 1)
    backing = np.median(key[:20].ravel())
    alpha = np.clip(1 - (key / backing - 0.06) / 0.86, 0, 1)
    # Take the magenta spill out of the edges.
    spill = np.clip(np.minimum(r, b) - g, 0, 1)[..., None] * np.array([1, 0, 1])
    out = np.dstack([np.clip(rgb - spill, 0, 1), alpha])
    image = Image.fromarray((out * 255).astype("uint8"), "RGBA")
    box = Image.fromarray(((alpha > 0.05) * 255).astype("uint8")).getbbox()
    image = image.crop(box)
    image.thumbnail((longest, longest), Image.LANCZOS)
    return image

for file, name in {"fish-clown": "FishClown", "fish-tang": "FishTang", "fish-yellow": "FishYellow", "fish-idol": "FishIdol",
                   "fish-tetra": "FishTetra", "fish-turtle": "FishTurtle"}.items():
    save(cut(art / f"{file}.png", 420), name, "png", optimize=True)
save(cut(art / "lantern.png", 520), "Lantern", "png", optimize=True)
for file, name in {"aqua-day": "AquaDay", "aqua-night": "AquaNight", "market-night": "MarketNight"}.items():
    save(Image.open(art / f"{file}.png").convert("RGB"), name, "jpg", quality=86)
