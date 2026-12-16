#!/usr/bin/env python3
"""
《灵纹产线：深渊撤离》现行 ComfyUI 美术管线（klein-editorial-snow-v3 严格合规）
对接本地 ComfyUI API (默认 http://127.0.0.1:8188)，调用：
- NoobAI-XL-v1.1 + GameArtTile + FolioPlate（产出 512x512 四方无缝有机风雪流场与版画侵蚀遮罩）
- FolioImpose (06 雪原 · 地图留白) + FolioPrint (#0E2EFF 专色克莱因蓝印刷与纸纤维颗粒)
- BiRefNet (birefnet.safetensors) 原生高精度主体抠图（从精修原画无损分出 4 层 2.5D 主页透明视差图层）

严禁修改或覆盖 assets/ASSET_MANIFEST.json 中的 4 张 SHA-256 锁定原画（只读 home_world.png）。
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


def _folio_print_paper_base(client: ComfyClient, relief_img: Image.Image, src_home: Image.Image) -> Image.Image:
    """Build layer_0_paper.png via ComfyUI FolioImpose (06 雪原 · 地图留白) + FolioPrint (#0E2EFF)."""
    remote_relief = client.upload_image(relief_img.convert("RGB"), "runeline_snow_relief_v2.png")
    dummy = Image.new("RGB", (256, 256), (255, 255, 255))
    remote_dummy = client.upload_image(dummy, "runeline_dummy_white_v2.png")
    g: dict[str, Any] = {
        "1": {"class_type": "LoadImage", "inputs": {"image": remote_relief}},
        "2": {"class_type": "LoadImage", "inputs": {"image": remote_dummy}},
        "3": {
            "class_type": "FolioPlate",
            "inputs": {"image": ["2", 0], "key": "整幅矩形", "cut": 0.90, "contrast": 1.0, "period": 6.0, "angle": 35.0, "amount": 0.0},
        },
        "4": {
            "class_type": "FolioImpose",
            "inputs": {
                "plate": ["3", 0],
                "matte": ["3", 1],
                "relief": ["1", 0],
                "layout": "06 雪原 · 地图留白",
                "size": "1320 × 720",
                "polarity": "跟随版式",
                "scale": 0.0,
                "dx": 0.0,
                "dy": 0.0,
                "rhythm": 0.85,
                "texture": 0.50,
                "variant": 2026,
            },
        },
        "5": {
            "class_type": "FolioPrint",
            "inputs": {
                "values": ["4", 3],
                "spot": ["4", 1],
                "palette": "自定 HEX",
                "custom": "#0E2EFF",
                "opacity": 0.10,
                "grain": 0.22,
                "offset": 0.5,
            },
        },
        "6": {"class_type": "SaveImage", "inputs": {"images": ["5", 0], "filename_prefix": "RuneLine_layer0_folio_v2"}},
    }
    raw = client.run_prompt(g)["6"][0].convert("RGB")
    left = (raw.width - 1280) // 2
    cropped = raw.crop((left, 0, left + 1280, 720))
    folio_arr = np.asarray(cropped, dtype=np.float32) / 255.0
    # Soft high-key gallery snow paper keeping FolioImpose winter relief & grain (zero distracting branches at top)
    yy, _ = np.mgrid[0:720, 0:1280].astype(np.float32)
    top_fade = np.clip((yy - 165.0) / 140.0, 0.0, 1.0)[:, :, None]
    lifted = 0.962 * (1.0 - top_fade * 0.55) + np.clip(0.855 + folio_arr * 0.145, 0.0, 1.0) * (top_fade * 0.55)
    # Blend in the delicate bottom-left/bottom-center topographic contours from home_world.png cleanly
    hw = np.asarray(src_home.convert("RGB"), dtype=np.float32) / 255.0
    yy2, xx2 = np.mgrid[0:720, 0:1280].astype(np.float32)
    contour_zone = (
        np.clip((yy2 - 515.0) / 45.0, 0.0, 1.0)
        * np.clip((680.0 - xx2) / 90.0, 0.0, 1.0)
        * np.clip((xx2 - 190.0) / 60.0, 0.0, 1.0)
    )[:, :, None]
    # Multiply subtle dark contour hairlines onto the FolioImpose snow paper
    contour_ink = np.clip(hw / 0.965, 0.0, 1.0)
    merged = np.clip(lifted * (1.0 - contour_zone) + (lifted * contour_ink) * contour_zone, 0.0, 1.0)
    return Image.fromarray((merged * 255.0).astype(np.uint8), mode="RGB")


def generate_home_layers(client: ComfyClient) -> None:
    """
    Build 4 museum-grade 2.5D parallax Home layers (1280x720) using:
    - ComfyUI FolioImpose + FolioPrint (#0E2EFF) for Layer 0 snowfield paper
    - ComfyUI BiRefNet + paper-key matting on read-only home_world.png for Layers 1 & 2 (preserving exact art quality!)
    - Crisp studio-chrome elliptical foreground spheres for Layer 3
    """
    if not HOME_WORLD_PATH.is_file():
        raise FileNotFoundError(f"Missing read-only source artwork: {HOME_WORLD_PATH}")
    LAYER_DIR.mkdir(parents=True, exist_ok=True)

    W, H = 1280, 720
    CX, CY = 640, 350
    src_home = Image.open(HOME_WORLD_PATH).convert("RGB")
    hw_arr = np.asarray(src_home, dtype=np.float32)

    relief_path = TEX_DIR / "snow_flow_tile.png"
    relief_img = Image.open(relief_path) if relief_path.is_file() else Image.new("L", (512, 512), 235)

    # ---------------- LAYER 0: FolioImpose + FolioPrint Archival Snowfield Paper ----------------
    print("[ComfyUI] Building layer_0_paper.png via FolioImpose + FolioPrint (#0E2EFF)...", flush=True)
    layer0 = _folio_print_paper_base(client, relief_img, src_home)
    layer0.save(LAYER_DIR / "layer_0_paper.png", "PNG", optimize=True)

    # ---------------- LAYER 1: Top Chrome Shards + Diagonal Shadows + Bottom-Right Alpine Ridge ----------------
    print("[ComfyUI] Extracting layer_1_horizon.png via BiRefNet + paper-key matte...", flush=True)
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)

    # BiRefNet mask on bottom-right alpine ridge crop (x: 620..1280, y: 470..720)
    ridge_box = (620, 470, 1280, 720)
    ridge_crop = src_home.crop(ridge_box)
    ridge_bi = _birefnet_mask(client, ridge_crop, "runeline_hw_ridge.png", "RuneLine_hw_ridge_bi")
    ridge_pk = _paper_key_alpha(np.asarray(ridge_crop, dtype=np.float32), bg_lum=244.0, soft=20.0)
    ridge_alpha_full = np.zeros((H, W), dtype=np.float32)
    # Union BiRefNet solid rock interior with crisp halftone dot fringe, strictly below the diagonal mountain silhouette
    ridge_combined = np.clip(np.maximum(ridge_bi, ridge_pk * 0.92), 0.0, 1.0)
    ry, rx = np.mgrid[0:250, 0:660].astype(np.float32)
    gx_r = rx + 620.0
    gy_r = ry + 470.0
    # Exclude central compass & top-left flat paper contours; keep ONLY the actual lower-right alpine mountain massif
    below_ridge_line = np.clip((gy_r - (710.0 - 0.48 * np.maximum(0.0, gx_r - 650.0))) / 28.0, 0.0, 1.0)
    outside_compass = np.clip((np.hypot(gx_r - 640.0, gy_r - 350.0) - 210.0) / 14.0, 0.0, 1.0)
    ridge_alpha_full[470:720, 620:1280] = ridge_combined * below_ridge_line * outside_compass

    # Top chrome shards + top telemetry waveform + pale diagonal halftone shadows (strictly excluding central core ellipse!)
    dist_core = np.hypot((xx - 640.0) / 305.0, (yy - 350.0) / 210.0)
    outside_core = np.clip((dist_core - 0.88) / 0.14, 0.0, 1.0)
    top_zone = np.clip((285.0 - yy) / 85.0, 0.0, 1.0)
    # Include diagonal halftone shadow rays extending down-right from top shards
    diag_zone = (
        np.clip((365.0 - yy) / 90.0, 0.0, 1.0)
        * np.clip((xx - 430.0) / 70.0, 0.0, 1.0)
        * np.clip((1060.0 - xx) / 80.0, 0.0, 1.0)
    )
    top_pk = _paper_key_alpha(hw_arr, bg_lum=245.0, soft=16.0)
    top_alpha = top_pk * np.clip(np.maximum(top_zone, diag_zone), 0.0, 1.0) * outside_core

    l1_alpha = np.clip(np.maximum(ridge_alpha_full, top_alpha), 0.0, 1.0)
    l1_rgba = np.zeros((H, W, 4), dtype=np.uint8)
    l1_rgba[:, :, :3] = hw_arr.astype(np.uint8)
    l1_rgba[:, :, 3] = np.clip(l1_alpha * 255.0, 0, 255).astype(np.uint8)
    Image.fromarray(l1_rgba, mode="RGBA").save(LAYER_DIR / "layer_1_horizon.png", "PNG", optimize=True)

    # ---------------- LAYER 2: Centerpiece Liquid-Chrome Icosahedron + Optical Rings + Klein Burst & Lunar Arc ----------------
    print("[ComfyUI] Extracting layer_2_core.png via BiRefNet + radial optical matte...", flush=True)
    core_box = (390, 165, 890, 535)
    core_crop = src_home.crop(core_box)
    core_bi = _birefnet_mask(client, core_crop, "runeline_hw_core.png", "RuneLine_hw_core_bi")
    core_pk = _paper_key_alpha(np.asarray(core_crop, dtype=np.float32), bg_lum=244.0, soft=18.0)

    # Keep central icosahedron + concentric rings + Klein halftone burst + lunar phases (radius <= 202px around (640, 350)),
    # while cleanly excluding the outer elliptical orbits & outer chrome spheres (which move to Layer 3!)
    cy_l, cx_l = np.mgrid[0:370, 0:500].astype(np.float32)
    gx_l = cx_l + 390.0
    gy_l = cy_l + 165.0
    d_c = np.hypot(gx_l - 640.0, gy_l - 350.0)
    # Tight circular window encompassing icosahedron + concentric compass + Klein burst + lunar arc + prism tips
    keep_core = np.clip((196.0 - d_c) / 16.0, 0.0, 1.0)
    # Explicitly mask out the 2 small left/right outer orbiting spheres inside original home_world.png so zero ghost spheres remain
    for sx, sy, sr in [(450.0, 456.0, 28.0), (428.0, 381.0, 20.0), (846.0, 267.0, 22.0), (845.0, 344.0, 28.0)]:
        d_s = np.hypot(gx_l - sx, gy_l - sy)
        keep_core *= np.clip((d_s - sr) / 6.0, 0.0, 1.0)

    # Solid core interior uses BiRefNet + paper key; rings & Klein-Blue halftone dots stay razor-sharp via paper_key
    core_alpha_crop = np.clip(np.maximum(core_bi * 0.92, core_pk) * keep_core, 0.0, 1.0)
    l2_rgba = np.zeros((H, W, 4), dtype=np.uint8)
    l2_rgba[165:535, 390:890, :3] = np.asarray(core_crop, dtype=np.uint8)
    l2_rgba[165:535, 390:890, 3] = np.clip(core_alpha_crop * 255.0, 0, 255).astype(np.uint8)
    Image.fromarray(l2_rgba, mode="RGBA").save(LAYER_DIR / "layer_2_core.png", "PNG", optimize=True)

    # ---------------- LAYER 3: Closest Foreground Parallax (Hairline Orbits + 4 Glossy Liquid-Chrome Spheres) ----------------
    print("[ComfyUI] Building layer_3_orbits.png foreground chrome spheres & elliptical hairlines...", flush=True)
    ov3 = Image.new("RGBA", (W * 2, H * 2), (0, 0, 0, 0))
    od3 = ImageDraw.Draw(ov3, "RGBA")
    cx2, cy2 = CX * 2, CY * 2
    for rx, ry, rot_deg, alpha_line in [(540, 178, -14.0, 205), (410, 126, -16.0, 155)]:
        pts = []
        ca, sa = math.cos(math.radians(rot_deg)), math.sin(math.radians(rot_deg))
        for deg in range(0, 361, 2):
            th = math.radians(deg)
            u, v = rx * math.cos(th), ry * math.sin(th)
            pts.append((cx2 + u * ca - v * sa, cy2 + u * sa + v * ca))
        od3.line(pts, fill=(22, 32, 54, alpha_line), width=2)

    def draw_chrome_sphere(px: int, py: int, rad: int) -> None:
        s = rad * 2 + 8
        sy_g, sx_g = np.mgrid[0:s, 0:s].astype(np.float32) - (s * 0.5)
        r_n = np.hypot(sx_g, sy_g) / float(rad)
        inside = r_n <= 1.0
        nz = np.sqrt(np.clip(1.0 - r_n * r_n, 0.0, 1.0))
        nx, ny = sx_g / float(rad), sy_g / float(rad)
        horizon = np.exp(-((ny + 0.05) / 0.22) ** 2)
        sky = np.clip(-ny * 0.7 + 0.55, 0.0, 1.0)
        bounce = np.clip(ny * 0.8 - 0.15, 0.0, 1.0) * 0.65
        spec = np.exp(-((nx + 0.34) ** 2 + (ny + 0.38) ** 2) / 0.045)
        fresnel = (1.0 - nz) ** 2.4
        lum = np.clip(sky * 0.85 - horizon * 0.72 + bounce + spec * 0.95 + fresnel * 0.22, 0.04, 1.0)

        sp = np.zeros((s, s, 4), dtype=np.uint8)
        sp[:, :, 0] = np.clip(lum * 242.0, 0, 255).astype(np.uint8)
        sp[:, :, 1] = np.clip(lum * 246.0, 0, 255).astype(np.uint8)
        sp[:, :, 2] = np.clip((lum * 252.0) + fresnel * 34.0, 0, 255).astype(np.uint8)
        aa = np.clip((1.0 - r_n) * float(rad) * 0.85 + 0.5, 0.0, 1.0) * inside
        sp[:, :, 3] = np.clip(aa * 255.0, 0, 255).astype(np.uint8)
        ov3.alpha_composite(Image.fromarray(sp, mode="RGBA"), (px - s // 2, py - s // 2))

    for deg, rx, ry, rot_deg, rad in [
        (146, 540, 178, -14.0, 32),
        (184, 410, 126, -16.0, 18),
        (356, 410, 126, -16.0, 30),
        (320, 540, 178, -14.0, 19),
    ]:
        th = math.radians(deg)
        ca, sa = math.cos(math.radians(rot_deg)), math.sin(math.radians(rot_deg))
        u, v = rx * math.cos(th), ry * math.sin(th)
        draw_chrome_sphere(int(cx2 + u * ca - v * sa), int(cy2 + u * sa + v * ca), rad)

    ov3.resize((W, H), Image.Resampling.LANCZOS).save(LAYER_DIR / "layer_3_orbits.png", "PNG", optimize=True)
    print(f"  -> Saved all 4 ComfyUI 2.5D layers into {LAYER_DIR}", flush=True)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="ComfyUI klein-editorial-snow-v3 texture & 2.5D layer generator")
    parser.add_argument("--url", default=DEFAULT_COMFY_URL, help="ComfyUI server URL (default: http://127.0.0.1:8188)")
    parser.add_argument("--only", choices=("all", "snow", "layers"), default="all")
    args = parser.parse_args(argv)

    client = ComfyClient(args.url)
    stats = client.check_ready()
    print(f"[ComfyUI] Connected to {args.url} (v{stats.get('system', {}).get('comfyui_version')})", flush=True)

    if args.only in ("all", "snow"):
        generate_snow_textures(client)
    if args.only in ("all", "layers"):
        generate_home_layers(client)

    print("[ComfyUI] Done. Update assets/ASSET_MANIFEST.json and run python tools/check_project.py.", flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
