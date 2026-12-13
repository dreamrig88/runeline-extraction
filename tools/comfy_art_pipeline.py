#!/usr/bin/env python3
"""
本地 ComfyUI 暗黑厚涂美术批量生产管线（对接本机 E:/ComfyUI + RTX 5060 8GB）
支持 --auto-server：自动临时拉起本地 ComfyUI，批量渲染并压缩为轻量游戏贴图后自动关闭释放显存。

本机实测权重：
  - Checkpoint: waiIllustriousSDXL_v170.safetensors
  - LoRA: Guweiz_Illustrious_v1.safetensors / WLOP_Illustrious_v1.safetensors
"""

from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
import time
import urllib.request
from pathlib import Path

COMFY_DIR = Path("E:/ComfyUI")
COMFY_PY = COMFY_DIR / ".venv" / "Scripts" / "python.exe"
COMFY_URL = "http://127.0.0.1:8188"
OUT_DIR = Path(__file__).resolve().parent.parent / "assets" / "art"

PRESETS = {
    "cover_workshop": {
        "width": 768,
        "height": 1152,
        "out_size": (540, 810),
        "checkpoint": "waiIllustriousSDXL_v170.safetensors",
        "lora": "Guweiz_Illustrious_v1.safetensors",
        "lora_strength": 0.72,
        "seed": 202612131,
        "steps": 24,
        "positive": (
            "masterpiece, best quality, newest, painterly dark fantasy, neo-chinese cyberpunk alchemy workshop, "
            "a cool mysterious female arcane artificer in dark obsidian and antique gilded crimson robe, "
            "standing before a floating glowing golden rune grid and ancient luminous jade seal artifact, "
            "dramatic golden rim lighting, deep shadows, volumetric mist, Guweiz atmospheric lighting, cinematic"
        ),
        "negative": (
            "lowres, bad anatomy, bad hands, extra fingers, text, watermark, signature, logo, ui, border, "
            "jpeg artifacts, blurry, bright white background, pastel, flat colors, chibi, ugly"
        ),
    },
    "agent_01_neutral": {
        "width": 704,
        "height": 832,
        "out_size": (440, 512),
        "checkpoint": "waiIllustriousSDXL_v170.safetensors",
        "lora": "Guweiz_Illustrious_v1.safetensors",
        "lora_strength": 0.70,
        "seed": 202612132,
        "steps": 24,
        "positive": (
            "masterpiece, best quality, newest, upper body character portrait, enigmatic female neo-chinese arcane rune-smith, "
            "black obsidian and antique gold embroidered collar coat, crimson silk tassel, calm amber eyes, "
            "holding a glowing golden geometric rune compass, dark moody obsidian background with floating golden embers, "
            "dramatic chiaroscuro, WLOP painterly brushstrokes, high detail face"
        ),
        "negative": (
            "lowres, bad anatomy, bad hands, extra fingers, text, watermark, signature, blurry, "
            "bright background, flat shading, cartoon, chibi, multiple girls"
        ),
    },
    "bg_corridor": {
        "width": 896,
        "height": 512,
        "out_size": (720, 405),
        "checkpoint": "waiIllustriousSDXL_v170.safetensors",
        "lora": "Guweiz_Illustrious_v1.safetensors",
        "lora_strength": 0.75,
        "seed": 202612133,
        "steps": 22,
        "positive": (
            "masterpiece, best quality, no humans, scenery, wide environment concept art, "
            "ancient subterranean neo-chinese obsidian stone corridor receding into dark teal mist, "
            "carved dark bronze pillars inlaid with faint glowing antique gold rune lines, distant crimson lantern haze, "
            "dramatic cinematic lighting, painterly dark fantasy game background"
        ),
        "negative": (
            "1girl, 1boy, human, person, character, text, watermark, signature, ui, blurry, lowres, bright daytime"
        ),
    },
    "bg_furnace": {
        "width": 896,
        "height": 512,
        "out_size": (720, 405),
        "checkpoint": "waiIllustriousSDXL_v170.safetensors",
        "lora": "Guweiz_Illustrious_v1.safetensors",
        "lora_strength": 0.75,
        "seed": 202612134,
        "steps": 22,
        "positive": (
            "masterpiece, best quality, no humans, scenery, wide environment concept art, "
            "colossal subterranean neo-chinese alchemy furnace hall, giant suspended dark bronze cauldrons and chains, "
            "molten amber gold firelight, glowing crimson talisman rings drifting through dark smoke, "
            "dramatic chiaroscuro, painterly dark fantasy cyberpunk game background"
        ),
        "negative": (
            "1girl, 1boy, human, person, character, text, watermark, signature, ui, blurry, lowres, bright daytime"
        ),
    },
    "bg_vault": {
        "width": 896,
        "height": 512,
        "out_size": (720, 405),
        "checkpoint": "waiIllustriousSDXL_v170.safetensors",
        "lora": "Guweiz_Illustrious_v1.safetensors",
        "lora_strength": 0.72,
        "seed": 202612135,
        "steps": 22,
        "positive": (
            "masterpiece, best quality, no humans, scenery, wide environment concept art, "
            "imperial subterranean gilded abyss treasure vault, towering obsidian gates with glowing gold dragon runes, "
            "floating emerald jade relics and golden dust beams in dark void, epic dark fantasy atmosphere, painterly"
        ),
        "negative": (
            "1girl, 1boy, human, person, character, text, watermark, signature, ui, blurry, lowres, bright daytime"
        ),
    },
}


def is_server_alive(url: str) -> bool:
    try:
        with urllib.request.urlopen(f"{url}/system_stats", timeout=2) as resp:
            return resp.status == 200
    except Exception:
        return False


def build_workflow(preset: dict, prefix: str) -> dict:
    return {
        "1": {"class_type": "CheckpointLoaderSimple", "inputs": {"ckpt_name": preset["checkpoint"]}},
        "2": {
            "class_type": "LoraLoader",
            "inputs": {
                "model": ["1", 0],
                "clip": ["1", 1],
                "lora_name": preset["lora"],
                "strength_model": preset["lora_strength"],
                "strength_clip": preset["lora_strength"],
            },
        },
        "3": {"class_type": "CLIPTextEncode", "inputs": {"text": preset["positive"], "clip": ["2", 1]}},
        "4": {"class_type": "CLIPTextEncode", "inputs": {"text": preset["negative"], "clip": ["2", 1]}},
        "5": {"class_type": "EmptyLatentImage", "inputs": {"width": preset["width"], "height": preset["height"], "batch_size": 1}},
        "6": {
            "class_type": "KSampler",
            "inputs": {
                "model": ["2", 0],
                "positive": ["3", 0],
                "negative": ["4", 0],
                "latent_image": ["5", 0],
                "seed": preset["seed"],
                "steps": preset["steps"],
                "cfg": 5.5,
                "sampler_name": "euler_ancestral",
                "scheduler": "normal",
                "denoise": 1.0,
            },
        },
        "7": {"class_type": "VAEDecode", "inputs": {"samples": ["6", 0], "vae": ["1", 2]}},
        "8": {"class_type": "SaveImage", "inputs": {"images": ["7", 0], "filename_prefix": prefix}},
    }


def render_one(url: str, name: str, preset: dict) -> Path:
    wf = build_workflow(preset, f"RuneLine_{name}")
    payload = json.dumps({"prompt": wf}).encode("utf-8")
    req = urllib.request.Request(f"{url}/prompt", data=payload, headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=20) as resp:
        res = json.loads(resp.read().decode("utf-8"))
    prompt_id = res["prompt_id"]
    print(f"[ComfyUI] Queued {name} -> {prompt_id}", flush=True)

    for _ in range(240):
        time.sleep(1.5)
        with urllib.request.urlopen(f"{url}/history/{prompt_id}", timeout=15) as hresp:
            hist = json.loads(hresp.read().decode("utf-8"))
        if prompt_id in hist:
            entry = hist[prompt_id]
            status = entry.get("status", {})
            if status.get("status_str") == "error":
                raise RuntimeError(f"ComfyUI execution error for {name}: {status}")
            outputs_map = entry.get("outputs", {})
            if "8" not in outputs_map:
                if status.get("completed"):
                    raise RuntimeError(f"ComfyUI completed without node 8 output for {name}: {entry}")
                continue
            outputs = outputs_map["8"]["images"]
            img = outputs[0]
            fname = img["filename"]
            sub = img.get("subfolder", "")
            dl_url = f"{url}/view?filename={fname}&subfolder={sub}&type=output"
            OUT_DIR.mkdir(parents=True, exist_ok=True)
            raw_dest = OUT_DIR / f"{name}.raw.png"
            final_dest = OUT_DIR / f"{name}.png"
            urllib.request.urlretrieve(dl_url, raw_dest)
            # Resize & optimize via Pillow if available
            try:
                from PIL import Image
                with Image.open(raw_dest) as im:
                    im = im.convert("RGB")
                    if "out_size" in preset:
                        im = im.resize(preset["out_size"], Image.Resampling.LANCZOS)
                    im.save(final_dest, format="PNG", optimize=True)
                raw_dest.unlink(missing_ok=True)
            except Exception:
                raw_dest.replace(final_dest)
            kb = final_dest.stat().st_size / 1024.0
            print(f"[ComfyUI] Saved {final_dest.name} ({kb:.1f} KB)", flush=True)
            return final_dest
    raise TimeoutError(f"Timed out waiting for {name}")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--batch", choices=["phase2a"] + list(PRESETS.keys()), default="phase2a")
    parser.add_argument("--auto-server", action="store_true")
    parser.add_argument("--skip-existing", action="store_true")
    parser.add_argument("--url", default=COMFY_URL)
    args = parser.parse_args()

    targets = list(PRESETS.keys()) if args.batch == "phase2a" else [args.batch]
    if args.skip_existing:
        targets = [t for t in targets if not (OUT_DIR / f"{t}.png").exists()]
    if not targets:
        print("[ComfyUI] All requested targets already exist.", flush=True)
        return 0
    proc = None
    try:
        if not is_server_alive(args.url):
            if not args.auto_server:
                print(f"ComfyUI not running at {args.url}. Re-run with --auto-server or launch 启动ComfyUI.bat.")
                return 1
            print("[ComfyUI] Launching temporary headless server on RTX 5060...", flush=True)
            env = os.environ.copy()
            env["UV_CACHE_DIR"] = str(COMFY_DIR / ".uv-cache")
            env["HF_HOME"] = str(COMFY_DIR / ".hf-cache")
            proc = subprocess.Popen(
                [
                    str(COMFY_PY), "main.py",
                    "--listen", "127.0.0.1", "--port", "8188",
                    "--disable-fast-disk",
                ],
                cwd=str(COMFY_DIR),
                env=env,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
            ready = False
            for _ in range(90):
                time.sleep(1.5)
                if is_server_alive(args.url):
                    ready = True
                    break
            if not ready:
                print("[ComfyUI] Server failed to come online in time.", file=sys.stderr)
                return 1
            print("[ComfyUI] Online on port 8188!", flush=True)

        for name in targets:
            render_one(args.url, name, PRESETS[name])
        print("[ComfyUI] All requested assets rendered cleanly!", flush=True)
        return 0
    finally:
        if proc is not None:
            print("[ComfyUI] Shutting down temporary server to free 8GB VRAM...", flush=True)
            proc.terminate()
            try:
                proc.wait(timeout=10)
            except subprocess.TimeoutExpired:
                proc.kill()
            print("[ComfyUI] Server stopped cleanly.", flush=True)


if __name__ == "__main__":
    raise SystemExit(main())
