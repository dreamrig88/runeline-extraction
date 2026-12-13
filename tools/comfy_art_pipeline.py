#!/usr/bin/env python3
"""
本地 ComfyUI 暗黑厚涂美术批量生产管线（对接本机 E:/ComfyUI + RTX 5060）
已针对本机实测下载的权重定制：
  - Checkpoint: waiIllustriousSDXL_v170.safetensors (备选 NoobAI-XL-v1.1.safetensors)
  - LoRA: Guweiz_Illustrious_v1.safetensors / WLOP_Illustrious_v1.safetensors
  - Upscaler: 4x-AnimeSharp.pth
使用方式：先启动 E:/ComfyUI/启动ComfyUI.bat (默认端口 8188)，然后运行：
  python tools/comfy_art_pipeline.py --target cover
  python tools/comfy_art_pipeline.py --target agent_01
"""

from __future__ import annotations

import argparse
import json
import time
import urllib.request
from pathlib import Path

COMFY_URL = "http://127.0.0.1:8188"
OUT_DIR = Path(__file__).resolve().parent.parent / "assets" / "art" / "comfy"

PRESETS = {
    "cover": {
        "width": 768,
        "height": 1152,
        "checkpoint": "waiIllustriousSDXL_v170.safetensors",
        "lora": "Guweiz_Illustrious_v1.safetensors",
        "lora_strength": 0.72,
        "seed": 202612131,
        "positive": (
            "masterpiece, best quality, newest, painterly dark fantasy, neo-chinese cyberpunk alchemy workshop, "
            "a cool mysterious female arcane artificer in dark obsidian and antique gilded crimson robe, "
            "floating glowing golden rune grid and ancient glowing jade relic in front of her, "
            "dramatic rim lighting, volumetric mist, rich shadows, Guweiz lighting, cinematic composition"
        ),
        "negative": (
            "lowres, bad anatomy, bad hands, text, watermark, signature, logo, jpeg artifacts, blurry, "
            "bright pastel background, flat colors, chibi, ugly"
        ),
    },
    "agent_01": {
        "width": 768,
        "height": 1024,
        "checkpoint": "waiIllustriousSDXL_v170.safetensors",
        "lora": "WLOP_Illustrious_v1.safetensors",
        "lora_strength": 0.68,
        "seed": 202612132,
        "positive": (
            "masterpiece, best quality, upper body portrait, enigmatic female rune-smith investigator, "
            "black and antique gold chinese collar coat, crimson silk ribbon, amber eyes, holding glowing golden compass, "
            "dark obsidian void background with faint golden dust, dramatic chiaroscuro, painterly"
        ),
        "negative": (
            "lowres, bad anatomy, extra fingers, text, watermark, blurry, bright white background, flat shading"
        ),
    },
}


def build_workflow(preset: dict) -> dict:
    return {
        "1": {
            "class_type": "CheckpointLoaderSimple",
            "inputs": {"ckpt_name": preset["checkpoint"]},
        },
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
        "3": {
            "class_type": "CLIPTextEncode",
            "inputs": {"text": preset["positive"], "clip": ["2", 1]},
        },
        "4": {
            "class_type": "CLIPTextEncode",
            "inputs": {"text": preset["negative"], "clip": ["2", 1]},
        },
        "5": {
            "class_type": "EmptyLatentImage",
            "inputs": {"width": preset["width"], "height": preset["height"], "batch_size": 1},
        },
        "6": {
            "class_type": "KSampler",
            "inputs": {
                "model": ["2", 0],
                "positive": ["3", 0],
                "negative": ["4", 0],
                "latent_image": ["5", 0],
                "seed": preset["seed"],
                "steps": 28,
                "cfg": 5.5,
                "sampler_name": "euler_ancestral",
                "scheduler": "normal",
                "denoise": 1.0,
            },
        },
        "7": {
            "class_type": "VAEDecode",
            "inputs": {"samples": ["6", 0], "vae": ["1", 2]},
        },
        "8": {
            "class_type": "SaveImage",
            "inputs": {"images": ["7", 0], "filename_prefix": "RuneLine_Asset"},
        },
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--target", choices=list(PRESETS.keys()), default="cover")
    parser.add_argument("--url", default=COMFY_URL)
    args = parser.parse_args()

    wf = build_workflow(PRESETS[args.target])
    payload = json.dumps({"prompt": wf}).encode("utf-8")
    req = urllib.request.Request(
        f"{args.url}/prompt",
        data=payload,
        headers={"Content-Type": "application/json"},
    )
    try:
        with urllib.request.urlopen(req, timeout=15) as resp:
            res = json.loads(resp.read().decode("utf-8"))
    except Exception as exc:
        print(f"[INFO] 无法连接本地 ComfyUI ({args.url}): {exc}")
        print("请先双击运行 E:/ComfyUI/启动ComfyUI.bat 后重试。")
        return 1

    prompt_id = res["prompt_id"]
    print(f"Queued {args.target} -> prompt_id={prompt_id}")
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    for _ in range(180):
        time.sleep(1.5)
        with urllib.request.urlopen(f"{args.url}/history/{prompt_id}", timeout=15) as hresp:
            hist = json.loads(hresp.read().decode("utf-8"))
        if prompt_id in hist:
            outputs = hist[prompt_id]["outputs"]["8"]["images"]
            for img in outputs:
                fname = img["filename"]
                sub = img.get("subfolder", "")
                dl_url = f"{args.url}/view?filename={fname}&subfolder={sub}&type=output"
                dest = OUT_DIR / f"{args.target}.png"
                urllib.request.urlretrieve(dl_url, dest)
                print(f"Saved: {dest}")
            return 0
    print("Timed out waiting for ComfyUI render.")
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
