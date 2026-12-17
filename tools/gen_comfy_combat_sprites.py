"""Generate and inspect the M3 combat plates via a local ComfyUI server."""
import argparse
import json

import numpy as np
from PIL import Image, ImageFilter, ImageOps

from gen_comfy_textures import BIREFNET_NAME, ROOT, ComfyClient, _paper_key_alpha, _sdxl_graph

OUT = ROOT / "assets/art/combat"
DNA = (
    "masterpiece, avant-garde editorial risograph printmaking illustration, high-contrast fine obsidian "
    "ink engraving linework, architectural geometric facets, brushed silver chrome plating, surgical vibrant "
    "Klein blue (#0E2EFF) glowing energy core accents, halftone dot shading texture, crisp iconic silhouette, "
    "isolated object centered on pure solid white (#FFFFFF) studio background, clean edges, no text, no watermark, "
    "no frame, no floor shadow, no human, no anime girl"
)
NEG = (
    "lowres, blurry, muddy colors, generic dark fantasy, brownish mud, clutter background, scenery, floor, "
    "cast shadow, text, signature, watermark, human, character face, anime girl, cropped, cut off, noisy background, jpeg artifacts"
)
DART = "sleek needle-winged obsidian ink mechanical dart construct, razor calligraphy geometric blades, glowing #0E2EFF Klein blue slit core, agile forward-leaning profile facing left"
ARMOR = "monolithic brutalist polygonal armored construct, layered silver engraved carapace plates, architectural ribs, radiant #0E2EFF Klein blue hexagonal prism barrier crest, heavy imposing profile facing left"
ORBIT = "hovering geometric astrolabe relic drone, suspended concentric silver compass rings, fractured obsidian prism shards orbiting a #0E2EFF Klein blue eye core, facing left"
WHALE = "monumental engraved mechanical abyssal leviathan relic construct, skeletal silver geometric ribs and concentric celestial compass halos, radiant #0E2EFF Klein blue reactor heart, imposing sculptural side profile facing left"
GUN = "monumental avant-garde sci-fi prism railgun turret monument, brushed titanium and obsidian engraving facets, crystalline #0E2EFF Klein blue focusing lens core, precision blueprint measurement ticks, sleek architectural silhouette facing right"
# Keyed by waves.json. Seed and orientation are recorded per approved plate.
PLATES = {
    400001: (DART, "mechanical attack hound, racing quadruped", 18104),
    400002: (ARMOR, "armored mechanical guardian beetle", 18204),
    400003: (ORBIT, "flying dark mist satellite", 18303),
    400004: (ORBIT, "giant twin crescent axe blades", 18405),
    400005: (ARMOR, "armored obsidian rhinoceros", 18504),
    400006: (WHALE, "mechanical shark", 18604),
    400007: (DART, "mechanical speed falcon, swept wings", 18704),
    400008: (WHALE, "giant armored humpback whale", 18804),
    400009: (ARMOR, "robotic horse, armored charging war horse", 18904),
    400010: (WHALE, "colossal mechanical blue whale, open maw and huge fins", 19005),
    0: (GUN, "single long horizontal gun barrel, mounted base, side view", 19103),
}
MIRROR = {0}


def render(client, subject, detail, seed):
    focus = f"{subject}, {detail}"
    if seed // 100 in (185, 186, 188, 189, 190):
        focus = f"({detail}:1.4), (full body:1.25), side view, looking left, solo, {subject}"
    graph = _sdxl_graph(f"{focus}, full body, side view, {DNA}", NEG, 896, 896, seed)
    graph.update({
        "7": {"class_type": "LoadBackgroundRemovalModel", "inputs": {"bg_removal_name": BIREFNET_NAME}},
        "8": {"class_type": "RemoveBackground", "inputs": {"bg_removal_model": ["7", 0], "image": ["6", 0]}},
        "9": {"class_type": "MaskToImage", "inputs": {"mask": ["8", 0]}},
        "10": {"class_type": "FolioPlate", "inputs": {
            "image": ["6", 0], "key": "白底深物", "cut": 0.93, "contrast": 1.24,
            "period": 7.0, "angle": 35.0, "amount": 0.44}},
    })
    for node, source in zip(("11", "12", "13"), ("6", "9", "10")):
        graph[node] = {"class_type": "PreviewImage", "inputs": {"images": [source, 0]}}
    results = client.run_prompt(graph, timeout_sec=600)
    return [results[node][0] for node in ("11", "12", "13")]


def finish(raw, mask, plate, size):
    rgb = np.asarray(raw.convert("RGB"), dtype=np.float32)
    alpha = np.asarray(mask.convert("L").resize(raw.size), dtype=np.float32) / 255
    if np.median(alpha[[0, -1]]) > 0.5:
        alpha = 1 - alpha
    alpha = np.clip((alpha - 0.12) / 0.84, 0, 1)
    # The segmentation model can fill negative space inside astrolabe rings.
    alpha *= _paper_key_alpha(rgb, bg_lum=242, soft=22)
    # Remove the white backing on antialiased contours before printing the silver and spot inks.
    a = alpha[:, :, None]
    clean = np.clip(255 + (rgb - 255) / np.maximum(a, 0.08), 0, 255)
    silver = np.asarray(plate.convert("L"), dtype=np.float32)[:, :, None]
    tone = clean.mean(axis=2, keepdims=True) * 0.46 + silver * 0.54
    ink = np.array([5, 12, 27]) + tone * [0.91, 0.93, 0.91]
    blue = np.clip((clean[:, :, 2:] - clean[:, :, :1] - 12) / 64, 0, 1)
    color = ink * (1 - blue) + blue * (np.array([14, 46, 255]) + (tone - 116) * 0.75)
    sprite = Image.fromarray(np.clip(color, 0, 255).astype("uint8"))
    sprite.putalpha(Image.fromarray((alpha * 255).astype("uint8")))
    bbox = sprite.getchannel("A").getbbox()
    if not bbox:
        raise ValueError("empty foreground")
    crop = sprite.crop(bbox)
    edge = round(size * 0.82)
    crop = ImageOps.contain(crop, (edge, edge), Image.Resampling.LANCZOS)
    result = Image.new("RGBA", (size, size))
    result.paste(crop, ((size - crop.width) // 2, (size - crop.height) // 2))
    return result


def verify(image, size):
    if image.mode != "RGBA" or image.size != (size, size):
        raise ValueError("format or size")
    alpha = image.getchannel("A")
    cover = float((np.asarray(alpha) > 0).mean())
    if not 0.15 <= cover <= 0.72 or alpha.getextrema() != (0, 255):
        raise ValueError(f"alpha coverage {cover:.3f}")
    x, y, right, bottom = alpha.getbbox()
    if not 0.08 <= min(x, y, size - right, size - bottom) / size <= 0.10:
        raise ValueError("unsafe edge")
    pixels = np.asarray(image)
    white = (pixels[:, :, :3].min(axis=2) >= 232) & (pixels[:, :, 3] > 128)
    if Image.fromarray(white.astype("uint8")).filter(ImageFilter.MinFilter(13)).getbbox():
        raise ValueError("white block")
    return cover


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--only", type=int, choices=PLATES)
    args = parser.parse_args()
    enemies = json.loads((ROOT / "data/waves.json").read_text(encoding="utf-8"))["enemies"]
    if {e["id"] for e in enemies} != set(PLATES) - {0}:
        raise ValueError("waves.json and plate register differ")
    OUT.mkdir(exist_ok=True)
    client = ComfyClient()
    for key, (subject, detail, seed) in PLATES.items():
        if args.only is not None and key != args.only:
            continue
        size = {0: 384, 400008: 384, 400010: 512}.get(key, 256)
        path = OUT / (f"enemy_{key}.png" if key else "prism_railgun.png")
        if args.check:
            print(path.name, verify(Image.open(path), size))
            continue
        for attempt in range(3):
            print(path.name, seed + attempt, flush=True)
            images = render(client, subject, detail, seed + attempt)
            try:
                result = finish(*images, size)
                if key in MIRROR:
                    result = ImageOps.mirror(result)
                print("coverage", verify(result, size), flush=True)
            except ValueError as err:
                print("Rejected", err, flush=True)
                if attempt == 2:
                    raise
                continue
            result.save(path, optimize=True)
            break


if __name__ == "__main__":
    main()
