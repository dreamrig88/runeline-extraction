#!/usr/bin/env python3
"""
《灵纹产线：深渊撤离》现行 ComfyUI 美术管线（klein-editorial-snow-v3 严格合规）
对接本地 ComfyUI API (默认 http://127.0.0.1:8188)，调用：
- NoobAI-XL-v1.1 + GameArtTile + FolioPlate（产出 512x512 四方无缝有机风雪流场与版画侵蚀遮罩）
- 制作人 `众生行记 · Folio / A03_蓝窗标本` 原生节点链（FolioPlate -> FolioImpose 03 标本·横向色窗 -> FolioPrint #0E2EFF），
  原生分版直出 1280x720 主页封面与 4 层无损 2.5D 透明视差图层（无需二次抠图猜边）

默认不覆盖 assets/ASSET_MANIFEST.json 中的 4 张 SHA-256 锁定原画；
仅在制作人明确视觉批准并显式传入 `--apply-home-world` 时同步写出 `assets/art/home_world.png`。
"""

from __future__ import annotations

import argparse
import io
import json
import math
import os
import time
import urllib.parse
import urllib.request
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
TEX_DIR = ROOT / "assets" / "textures"
LAYER_DIR = ROOT / "assets" / "art" / "home_layers"
HOME_WORLD_PATH = ROOT / "assets" / "art" / "home_world.png"
DEFAULT_COMFY_URL = os.environ.get("COMFY_URL", "http://127.0.0.1:8188").rstrip("/")
CKPT_NAME = "NoobAI-XL-v1.1.safetensors"
BIREFNET_NAME = "birefnet.safetensors"

NEG_COMMON = (
    "human, person, girl, boy, woman, man, face, portrait, character, anime girl, hands, fingers, "
    "text, letters, watermark, signature, logo, frame, border, warm colors, orange, yellow, green, "
    "red, anime style, cartoon, cute, blurry, lowres, jpeg artifacts"
)


class ComfyClient:
    def __init__(self, base_url: str = DEFAULT_COMFY_URL) -> None:
        self.base_url = base_url.rstrip("/")

    def check_ready(self) -> dict[str, Any]:
        with urllib.request.urlopen(f"{self.base_url}/system_stats", timeout=10) as resp:
            return json.loads(resp.read().decode("utf-8"))

    def upload_image(self, img: Image.Image, filename: str) -> str:
        buf = io.BytesIO()
        img.save(buf, format="PNG")
        raw = buf.getvalue()
        boundary = f"----RuneLineComfy{int(time.time() * 1000)}"
        body = b"".join([
            f"--{boundary}\r\n"
            f'Content-Disposition: form-data; name="image"; filename="{filename}"\r\n'
            f"Content-Type: image/png\r\n\r\n".encode("utf-8"),
            raw,
            f"\r\n--{boundary}\r\n"
            f'Content-Disposition: form-data; name="overwrite"\r\n\r\ntrue'
            f"\r\n--{boundary}--\r\n".encode("utf-8"),
        ])
        req = urllib.request.Request(
            f"{self.base_url}/upload/image",
            data=body,
            headers={"Content-Type": f"multipart/form-data; boundary={boundary}"},
            method="POST",
        )
        with urllib.request.urlopen(req, timeout=30) as resp:
            return str(json.loads(resp.read().decode("utf-8"))["name"])

    def run_prompt(self, graph: dict[str, Any], timeout_sec: float = 240.0) -> dict[str, list[Image.Image]]:
        payload = json.dumps({"prompt": graph}).encode("utf-8")
        req = urllib.request.Request(
            f"{self.base_url}/prompt",
            data=payload,
            headers={"Content-Type": "application/json"},
            method="POST",
        )
        with urllib.request.urlopen(req, timeout=20) as resp:
            prompt_id = json.loads(resp.read().decode("utf-8"))["prompt_id"]

        deadline = time.time() + timeout_sec
        while time.time() < deadline:
            with urllib.request.urlopen(f"{self.base_url}/history/{prompt_id}", timeout=15) as resp:
                hist = json.loads(resp.read().decode("utf-8"))
            if prompt_id in hist:
                entry = hist[prompt_id]
                status = entry.get("status", {})
                if status.get("status_str") == "error":
                    raise RuntimeError(f"ComfyUI execution failed: {status}")
                outputs = entry.get("outputs", {})
                images_by_node: dict[str, list[Image.Image]] = {}
                for node_id, node_out in outputs.items():
                    imgs: list[Image.Image] = []
                    for meta in node_out.get("images", []):
                        qs = urllib.parse.urlencode({
                            "filename": meta["filename"],
                            "subfolder": meta.get("subfolder", ""),
                            "type": meta.get("type", "output"),
                        })
                        with urllib.request.urlopen(f"{self.base_url}/view?{qs}", timeout=30) as ir:
                            imgs.append(Image.open(io.BytesIO(ir.read())).copy())
                    if imgs:
                        images_by_node[node_id] = imgs
                return images_by_node
            time.sleep(0.6)
        raise TimeoutError(f"ComfyUI prompt {prompt_id} timed out after {timeout_sec}s")


def _sdxl_graph(positive: str, negative: str, width: int, height: int, seed: int, steps: int = 20, cfg: float = 5.2) -> dict[str, Any]:
    return {
        "1": {"class_type": "CheckpointLoaderSimple", "inputs": {"ckpt_name": CKPT_NAME}},
        "2": {"class_type": "CLIPTextEncode", "inputs": {"text": positive, "clip": ["1", 1]}},
        "3": {"class_type": "CLIPTextEncode", "inputs": {"text": negative, "clip": ["1", 1]}},
        "4": {"class_type": "EmptyLatentImage", "inputs": {"width": width, "height": height, "batch_size": 1}},
        "5": {
            "class_type": "KSampler",
            "inputs": {
                "model": ["1", 0],
                "positive": ["2", 0],
                "negative": ["3", 0],
                "latent_image": ["4", 0],
                "seed": seed,
                "steps": steps,
                "cfg": cfg,
                "sampler_name": "euler_ancestral",
                "scheduler": "normal",
                "denoise": 1.0,
            },
        },
        "6": {"class_type": "VAEDecode", "inputs": {"samples": ["5", 0], "vae": ["1", 2]}},
    }


def _periodic_blur_gray(arr: np.ndarray, radius: float) -> np.ndarray:
    """Apply seamless periodic Gaussian blur without breaking tile boundaries."""
    pad = max(8, int(math.ceil(radius * 3.0)))
    padded = np.pad(arr, ((pad, pad), (pad, pad)), mode="wrap")
    blurred = Image.fromarray(np.clip(padded, 0, 255).astype(np.uint8), mode="L").filter(
        ImageFilter.GaussianBlur(radius=radius)
    )
    out = np.asarray(blurred, dtype=np.float32)
    return out[pad:-pad, pad:-pad]


def _normalize_gray(arr: np.ndarray, lo_pct: float = 2.0, hi_pct: float = 98.0) -> np.ndarray:
    lo, hi = np.percentile(arr, [lo_pct, hi_pct])
    if hi - lo > 1e-3:
        arr = np.clip((arr - lo) / (hi - lo), 0.0, 1.0) * 255.0
    return arr


def generate_snow_textures(client: ComfyClient) -> None:
    """Generate two 512x512 seamless organic blizzard & Risograph frost-grain maps via ComfyUI."""
    TEX_DIR.mkdir(parents=True, exist_ok=True)

    # 1. Silky organic blizzard/cloud flow field -> GameArtTile 512x512 + periodic multi-scale smooth
    print("[ComfyUI] Generating seamless snow_flow_tile.png via NoobAI-XL + GameArtTile...", flush=True)
    g1 = _sdxl_graph(
        positive=(
            "abstract soft monochrome cloud texture, gentle swirling snowstorm mist and silky atmospheric fog, "
            "delicate diagonal winter wind vapor wisps, smooth organic cloud turbulence, soft continuous greyscale "
            "mist gradients, painterly airbrush fog field, full frame seamless sky mist, no hard edges, no objects"
        ),
        negative=NEG_COMMON + ", sharp edges, crisp lines, geometric shapes, mountain, landscape, horizon, black blocks",
        width=896,
        height=896,
        seed=202612171,
        steps=20,
        cfg=4.8,
    )
    g1["7"] = {"class_type": "GameArtTile", "inputs": {"image": ["6", 0], "size": 512, "overlap": 0.25}}
    g1["8"] = {"class_type": "SaveImage", "inputs": {"images": ["7", 0], "filename_prefix": "RuneLine_snow_flow_v2"}}
    raw_flow = np.asarray(client.run_prompt(g1)["8"][0].convert("L"), dtype=np.float32)
    # Periodic smoothing removes any residual seam crease while retaining lush organic cloud billows
    smooth_flow = _normalize_gray(_periodic_blur_gray(raw_flow, 3.2) * 0.72 + _periodic_blur_gray(raw_flow, 9.5) * 0.28)
    flow_img = Image.fromarray(smooth_flow.astype(np.uint8), mode="L")
    flow_img.save(TEX_DIR / "snow_flow_tile.png", "PNG", optimize=True)
    print(f"  -> Saved {TEX_DIR / 'snow_flow_tile.png'} (512x512 seamless)", flush=True)

    # 2. Organic Risograph halftone frost-grain dissolve mask via ComfyUI FolioPlate + GameArtTile
    # High-pass balance removes linear edge gradients so GameArtTile wraps seamlessly across all 4 borders!
    print("[ComfyUI] Generating seamless snow_dissolve_mask.png via FolioPlate + GameArtTile...", flush=True)
    # Build an even-toned organic cloud base from snow_flow_tile (rolled + multi-octave) and run through ComfyUI FolioPlate + GameArtTile
    base_tile = smooth_flow
    rolled = (
        base_tile * 0.45
        + np.roll(np.roll(base_tile, 193, axis=0), 271, axis=1) * 0.35
        + np.roll(np.roll(base_tile[::-1, :], 97, axis=0), 149, axis=1) * 0.20
    )
    even_cloud = _normalize_gray(rolled - _periodic_blur_gray(rolled, 52.0) * 0.45 + 128.0, 2.0, 98.0)
    even_rgb = Image.fromarray(even_cloud.astype(np.uint8), mode="L").convert("RGB")
    remote_cloud = client.upload_image(even_rgb, "runeline_even_cloud_v3.png")
    g2: dict[str, Any] = {
        "1": {"class_type": "LoadImage", "inputs": {"image": remote_cloud}},
        "2": {
            "class_type": "FolioPlate",
            "inputs": {
                "image": ["1", 0],
                "key": "整幅矩形",
                "cut": 0.92,
                "contrast": 1.22,
                "period": 4.2,
                "angle": 35.0,
                "amount": 0.44,
            },
        },
        "3": {"class_type": "GameArtTile", "inputs": {"image": ["2", 0], "size": 512, "overlap": 0.22}},
        "4": {"class_type": "SaveImage", "inputs": {"images": ["3", 0], "filename_prefix": "RuneLine_snow_mask_v3"}},
    }
    raw_mask = np.asarray(client.run_prompt(g2)["4"][0].convert("L"), dtype=np.float32)
    dissolve = _normalize_gray(raw_mask * 0.48 + _periodic_blur_gray(raw_mask, 4.5) * 0.52, 2.0, 98.0)
    mask_img = Image.fromarray(dissolve.astype(np.uint8), mode="L")
    mask_img.save(TEX_DIR / "snow_dissolve_mask.png", "PNG", optimize=True)
    print(f"  -> Saved {TEX_DIR / 'snow_dissolve_mask.png'} (512x512 seamless balanced)", flush=True)


def _birefnet_mask(client: ComfyClient, crop_rgb: Image.Image, upload_name: str, prefix: str) -> np.ndarray:
    """Run ComfyUI native BiRefNet on an RGB crop and return float32 [0..1] foreground mask."""
    remote = client.upload_image(crop_rgb.convert("RGB"), upload_name)
    g: dict[str, Any] = {
        "1": {"class_type": "LoadImage", "inputs": {"image": remote}},
        "2": {"class_type": "LoadBackgroundRemovalModel", "inputs": {"bg_removal_name": BIREFNET_NAME}},
        "3": {"class_type": "RemoveBackground", "inputs": {"bg_removal_model": ["2", 0], "image": ["1", 0]}},
        "4": {"class_type": "MaskToImage", "inputs": {"mask": ["3", 0]}},
        "5": {"class_type": "SaveImage", "inputs": {"images": ["4", 0], "filename_prefix": prefix}},
    }
    mask_img = client.run_prompt(g)["5"][0].convert("L").resize(crop_rgb.size, Image.Resampling.LANCZOS)
    arr = np.asarray(mask_img, dtype=np.float32) / 255.0
    # Guarantee corners represent background (~0.0)
    corner_mean = float(np.mean([arr[:12, :12].mean(), arr[:12, -12:].mean(), arr[-12:, :12].mean(), arr[-12:, -12:].mean()]))
    if corner_mean > 0.5:
        arr = 1.0 - arr
    return np.clip(arr, 0.0, 1.0)


def _paper_key_alpha(rgb_arr: np.ndarray, bg_lum: float = 242.0, soft: float = 16.0) -> np.ndarray:
    """Compute clean ink/chrome/Klein-Blue alpha matte against snow-white paper background."""
    r, g, b = rgb_arr[:, :, 0], rgb_arr[:, :, 1], rgb_arr[:, :, 2]
    lum = 0.299 * r + 0.587 * g + 0.114 * b
    chroma = np.maximum(np.maximum(r, g), b) - np.minimum(np.minimum(r, g), b)
    # Any ink darker than snow paper OR any Klein-Blue chromatic stroke stays crisp opaque
    a_ink = np.clip((bg_lum - lum) / max(1.0, soft), 0.0, 1.0)
    a_blue = np.clip((chroma - 14.0) / 30.0, 0.0, 1.0)
    return np.clip(np.maximum(a_ink, a_blue), 0.0, 1.0)


def _run_folio_a03_passes(client: ComfyClient) -> tuple[Image.Image, Image.Image, Image.Image]:
    """
    Execute the producer's `众生行记 · Folio / A03_蓝窗标本` ComfyUI workflow at 1920x1080:
      - Pass A (scale=1.08): full A1 artwork + exact positioned whale matte from FolioImpose slot 2
      - Pass B (scale=0.0, identical variant=17): hole-free Klein-blue exhibition window & paper ground
    """
    g: dict[str, Any] = {
        "14": {"class_type": "LoadImage", "inputs": {"image": "folio_zs_whale.png"}},
        "15": {"class_type": "LoadImage", "inputs": {"image": "folio_zs_peak.png"}},
        "16": {
            "class_type": "FolioPlate",
            "inputs": {
                "image": ["14", 0],
                "key": "白底深物",
                "cut": 0.90,
                "contrast": 1.18,
                "period": 7.0,
                "angle": 35.0,
                "amount": 0.52,
            },
        },
        # Pass A: full A1 print with engraved abyssal whale centerpiece
        "17": {
            "class_type": "FolioImpose",
            "inputs": {
                "plate": ["16", 0],
                "matte": ["16", 1],
                "relief": ["15", 0],
                "layout": "03 标本 · 横向色窗",
                "size": "1920 × 1080",
                "polarity": "跟随版式",
                "scale": 1.08,
                "dx": 0.02,
                "dy": 0.0,
                "rhythm": 1.0,
                "texture": 1.12,
                "variant": 17,
            },
        },
        "18": {
            "class_type": "FolioPrint",
            "inputs": {
                "values": ["17", 0],
                "spot": ["17", 1],
                "palette": "自定 HEX",
                "custom": "#0E2EFF",
                "opacity": 1.0,
                "grain": 0.30,
                "offset": 0.75,
            },
        },
        "19": {"class_type": "SaveImage", "inputs": {"images": ["18", 0], "filename_prefix": "RuneLine_A03_full"}},
        "20": {"class_type": "MaskToImage", "inputs": {"mask": ["17", 2]}},
        "21": {"class_type": "SaveImage", "inputs": {"images": ["20", 0], "filename_prefix": "RuneLine_A03_matte"}},
        # Pass B: identical variant=17 plate with scale=0.0 -> hole-free Klein-blue window & archival ground
        "27": {
            "class_type": "FolioImpose",
            "inputs": {
                "plate": ["16", 0],
                "matte": ["16", 1],
                "relief": ["15", 0],
                "layout": "03 标本 · 横向色窗",
                "size": "1920 × 1080",
                "polarity": "跟随版式",
                "scale": 0.0,
                "dx": 0.02,
                "dy": 0.0,
                "rhythm": 1.0,
                "texture": 1.12,
                "variant": 17,
            },
        },
        "28": {
            "class_type": "FolioPrint",
            "inputs": {
                "values": ["27", 0],
                "spot": ["27", 1],
                "palette": "自定 HEX",
                "custom": "#0E2EFF",
                "opacity": 1.0,
                "grain": 0.30,
                "offset": 0.75,
            },
        },
        "29": {"class_type": "SaveImage", "inputs": {"images": ["28", 0], "filename_prefix": "RuneLine_A03_bg"}},
    }
    out = client.run_prompt(g)
    full_1920 = out["19"][0].convert("RGB")
    matte_1920 = out["21"][0].convert("L")
    bg_1920 = out["29"][0].convert("RGB")
    return full_1920, matte_1920, bg_1920


def generate_home_layers(client: ComfyClient, apply_home_world: bool = False) -> None:
    """
    Build 4 museum-grade 2.5D parallax Home layers (1280x720) directly from the producer's
    ComfyUI `众生行记 · Folio / A03_蓝窗标本` workflow (#0E2EFF Klein blue):
      - layer_0_paper.png   : archival paper, meridian planets, concentric arcs, right slab & alpine fractures
      - layer_1_horizon.png : hole-free electric Klein-blue exhibition window + notched 4-star card
      - layer_2_core.png    : exact FolioImpose-matted silver-white engraved abyssal whale centerpiece
      - layer_3_orbits.png  : subtle foreground celestial dust motes & broken micro-orbital arcs
    """
    LAYER_DIR.mkdir(parents=True, exist_ok=True)
    W, H = 1280, 720
    FW, FH = 1920, 1080

    print("[ComfyUI] Running Folio A03_蓝窗标本 (1920x1080 full + hole-free bg + native whale matte)...", flush=True)
    full_1920, matte_1920, bg_1920 = _run_folio_a03_passes(client)

    if apply_home_world:
        home_1280 = full_1920.resize((W, H), Image.Resampling.LANCZOS)
        home_1280.save(HOME_WORLD_PATH, "PNG", optimize=True)
        print(f"  -> Updated approved cover artwork: {HOME_WORLD_PATH} (1280x720)", flush=True)

    full_arr = np.asarray(full_1920, dtype=np.float32)
    matte_arr = np.asarray(matte_1920, dtype=np.float32) / 255.0
    bg_arr = np.asarray(bg_1920, dtype=np.float32)

    yy, xx = np.mgrid[0:FH, 0:FW].astype(np.float32)
    xn = xx / float(FW)
    yn = yy / float(FH)

    # Exact FolioImpose Mode 2 coordinates for the Klein-blue exhibition window & notched white 4-star card
    in_band = (xn > 0.197) & (xn < 0.790) & (yn > 0.316) & (yn < 0.726)
    in_star_card = (xn >= 0.162) & (xn <= 0.300) & (yn >= 0.696) & (yn <= 0.809)
    in_slab = (xn > 0.620) & (xn < 0.785)
    in_dark_block = (xn > 0.470) & (xn < 0.694) & (yn > 0.690) & (yn < 0.858)

    # ---------------- LAYER 0: Archival Paper + Meridian Planets + Orbits + Rock Fractures (no blue window) ----------------
    print("[ComfyUI] Composing layer_0_paper.png (archival paper & fractures without blue window cutout)...", flush=True)
    rng = np.random.default_rng(1703)
    paper_grain = rng.normal(0.0, 4.5, (FH, FW, 1)).astype(np.float32)
    l0_arr = bg_arr.copy()

    # Fill underneath the blue window & white star card with continuous archival paper / vertical slab / dark anchor
    # so +/-7px parallax drift between layer_0 and layer_1 never exposes a duplicate blue seam or hard hole.
    base_paper = np.full((FH, FW, 3), 243.0, dtype=np.float32) + paper_grain
    base_paper[in_slab] = np.clip(base_paper[in_slab] * 0.79, 0.0, 255.0)
    base_paper[in_dark_block] = np.clip(22.0 + paper_grain[in_dark_block] * 0.5, 10.0, 42.0)

    replace_l0 = in_band | in_star_card
    # Smooth 3px feather ONLY inside the replaced interior so outside paper, halftone dots, and planets stay 100% crisp
    l0_arr[replace_l0] = np.clip(base_paper[replace_l0], 0.0, 255.0)
    layer0_1280 = Image.fromarray(np.clip(l0_arr, 0, 255).astype(np.uint8), mode="RGB").resize(
        (W, H), Image.Resampling.LANCZOS
    )
    layer0_1280.save(LAYER_DIR / "layer_0_paper.png", "PNG", optimize=True)

    # ---------------- LAYER 1: Hole-Free Electric Klein-Blue Exhibition Window + Notched 4-Star Card ----------------
    print("[ComfyUI] Extracting layer_1_horizon.png (hole-free Klein-blue exhibition window + 4-star notch)...", flush=True)
    l1_mask = (in_band | in_star_card).astype(np.float32)
    # Soft tactile 1px antialias at print edges + subtle grounded shadow edge only under the blue rectangle
    l1_mask_im = Image.fromarray((l1_mask * 255.0).astype(np.uint8), mode="L").filter(ImageFilter.GaussianBlur(0.8))
    l1_alpha = np.asarray(l1_mask_im, dtype=np.float32) / 255.0
    l1_rgba = np.zeros((FH, FW, 4), dtype=np.uint8)
    l1_rgba[:, :, :3] = np.clip(bg_arr, 0, 255).astype(np.uint8)
    l1_rgba[:, :, 3] = np.clip(l1_alpha * 255.0, 0, 255).astype(np.uint8)
    Image.fromarray(l1_rgba, mode="RGBA").resize((W, H), Image.Resampling.LANCZOS).save(
        LAYER_DIR / "layer_1_horizon.png", "PNG", optimize=True
    )

    # ---------------- LAYER 2: Native FolioImpose-Matted Silver-White Engraved Abyssal Whale ----------------
    print("[ComfyUI] Extracting layer_2_core.png (native FolioImpose whale matte, zero ghost halo)...", flush=True)
    # Use FolioImpose's exact mathematical subject matte so every fin & engraving stroke stays razor-sharp
    whale_alpha = np.clip((matte_arr - 0.02) / 0.96, 0.0, 1.0)
    l2_rgba = np.zeros((FH, FW, 4), dtype=np.uint8)
    l2_rgba[:, :, :3] = np.clip(full_arr, 0, 255).astype(np.uint8)
    l2_rgba[:, :, 3] = np.clip(whale_alpha * 255.0, 0, 255).astype(np.uint8)
    Image.fromarray(l2_rgba, mode="RGBA").resize((W, H), Image.Resampling.LANCZOS).save(
        LAYER_DIR / "layer_2_core.png", "PNG", optimize=True
    )

    # ---------------- LAYER 3: Closest Foreground Celestial Dust & Delicate Broken Orbital Arcs ----------------
    print("[ComfyUI] Building layer_3_orbits.png (delicate exhibition glass dust & micro-orbital accents)...", flush=True)
    ov3 = Image.new("RGBA", (W * 2, H * 2), (0, 0, 0, 0))
    od3 = ImageDraw.Draw(ov3, "RGBA")
    cx2, cy2 = int(W * 2 * 0.500), int(H * 2 * 0.4854)

    # Delicate broken astronomical arc segments framing the specimen (curved only, so gentle +/-0.6deg drift stays seamless)
    for rx, ry, rot_deg, a0, a1, col in [
        (760, 250, -11.0, 14, 72, (255, 255, 255, 130)),
        (760, 250, -11.0, 196, 258, (14, 46, 255, 118)),
        (560, 175, 14.0, 118, 168, (255, 255, 255, 110)),
        (560, 175, 14.0, 300, 350, (14, 46, 255, 96)),
    ]:
        pts = []
        ca, sa = math.cos(math.radians(rot_deg)), math.sin(math.radians(rot_deg))
        for deg in range(a0, a1 + 1, 2):
            th = math.radians(deg)
            u, v = rx * math.cos(th), ry * math.sin(th)
            pts.append((cx2 + u * ca - v * sa, cy2 + u * sa + v * ca))
        od3.line(pts, fill=col, width=2)

    # Fine luminous white & Klein-blue floating print specks across the foreground depth plane
    rng3 = np.random.default_rng(409)
    for _ in range(38):
        px = float(rng3.uniform(W * 0.16, W * 0.86)) * 2.0
        py = float(rng3.uniform(H * 0.16, H * 0.80)) * 2.0
        rad = float(rng3.uniform(1.6, 4.2))
        is_blue = rng3.random() < 0.42
        col = (14, 46, 255, int(rng3.uniform(110, 185))) if is_blue else (255, 255, 255, int(rng3.uniform(145, 225)))
        od3.ellipse((px - rad, py - rad, px + rad, py + rad), fill=col)

    # Three tiny crisp 4-point exhibition reticle stars floating near the blue window corners
    for sx, sy, sr, col in [
        (W * 2 * 0.34, H * 2 * 0.28, 12, (14, 46, 255, 165)),
        (W * 2 * 0.72, H * 2 * 0.27, 10, (18, 28, 52, 145)),
        (W * 2 * 0.67, H * 2 * 0.76, 11, (255, 255, 255, 200)),
    ]:
        od3.line([(sx - sr, sy), (sx + sr, sy)], fill=col, width=2)
        od3.line([(sx, sy - sr), (sx, sy + sr)], fill=col, width=2)

    ov3.resize((W, H), Image.Resampling.LANCZOS).save(LAYER_DIR / "layer_3_orbits.png", "PNG", optimize=True)
    print(f"  -> Saved all 4 native Folio A03 2.5D layers into {LAYER_DIR}", flush=True)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="ComfyUI klein-editorial-snow-v3 texture & 2.5D layer generator")
    parser.add_argument("--url", default=DEFAULT_COMFY_URL, help="ComfyUI server URL (default: http://127.0.0.1:8188)")
    parser.add_argument("--only", choices=("all", "snow", "layers"), default="all")
    parser.add_argument(
        "--apply-home-world",
        action="store_true",
        help="Explicitly update assets/art/home_world.png after producer visual sign-off (must sync ASSET_MANIFEST.json SHA-256)",
    )
    args = parser.parse_args(argv)

    client = ComfyClient(args.url)
    stats = client.check_ready()
    print(f"[ComfyUI] Connected to {args.url} (v{stats.get('system', {}).get('comfyui_version')})", flush=True)

    if args.only in ("all", "snow"):
        generate_snow_textures(client)
    if args.only in ("all", "layers"):
        generate_home_layers(client, apply_home_world=args.apply_home_world)

    print("[ComfyUI] Done. Update assets/ASSET_MANIFEST.json and run python tools/check_project.py.", flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
