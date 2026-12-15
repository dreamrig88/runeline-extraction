#!/usr/bin/env python3
"""
Phase 2A 美术补全管线：
1. 从本机 ComfyUI 高质量封面 (cover_workshop.png) 精准裁切并暗角精修主代理立绘 agent_01_neutral.png（同角色 100% 一致性）
2. 合成三套暗黑鎏金新中式场景纵深背景图（bg_corridor / bg_furnace / bg_vault，720x405），
   专为战斗高对比度可读性调色（暗场纵深 + 建筑柱廊 + 浮光符阵 + 体积雾），后续也可随时由 comfy_art_pipeline.py 无缝覆写升级。
"""
from __future__ import annotations

import math
import random
from pathlib import Path
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

ART_DIR = Path(__file__).resolve().parent.parent / "assets" / "art"


def make_agent_portrait() -> None:
    cover = ART_DIR / "cover_workshop.png"
    with Image.open(cover) as im:
        im = im.convert("RGB")
        # cover is 540x810; character head & shoulders + rune halo sit nicely in x=45..495, y=10..534
        crop = im.crop((45, 10, 495, 534)).resize((440, 512), Image.Resampling.LANCZOS)
        crop = ImageEnhance.Sharpness(crop).enhance(1.12)
        crop = ImageEnhance.Contrast(crop).enhance(1.06)
        # Subtle bottom vignette so portrait blends cleanly into HUB dark obsidian card
        overlay = Image.new("RGBA", crop.size, (0, 0, 0, 0))
        od = ImageDraw.Draw(overlay)
        w, h = crop.size
        for y in range(int(h * 0.68), h):
            t = max(0.0, (y - h * 0.68) / (h * 0.32))
            a = int(175 * (t ** 1.6))
            od.line([(0, y), (w, y)], fill=(12, 9, 16, a))
        for y in range(0, 42):
            a = int(70 * ((42 - y) / 42.0) ** 1.5)
            od.line([(0, y), (w, y)], fill=(12, 9, 16, a))
        out = Image.alpha_composite(crop.convert("RGBA"), overlay).convert("RGB")
        out.save(ART_DIR / "agent_01_neutral.png", format="PNG", optimize=True)
        print(f"Saved agent_01_neutral.png ({(ART_DIR / 'agent_01_neutral.png').stat().st_size / 1024:.1f} KB)")


def _draw_radial_glow(img: Image.Image, cx: float, cy: float, radius: float, color: tuple[int, int, int], max_alpha: int) -> Image.Image:
    w, h = img.size
    glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(glow)
    steps = 18
    for i in range(steps, 0, -1):
        frac = i / steps
        r = radius * frac
        a = int(max_alpha * ((1.0 - frac) ** 1.8) / 2.2)
        if a <= 0:
            continue
        d.ellipse((cx - r, cy - r * 0.72, cx + r, cy + r * 0.72), fill=(color[0], color[1], color[2], a))
    glow = glow.filter(ImageFilter.GaussianBlur(radius=max(6, radius * 0.08)))
    return Image.alpha_composite(img, glow)


def _draw_rune_ring(layer: Image.Image, cx: float, cy: float, r: float, color: tuple[int, int, int, int], width: int = 2) -> None:
    d = ImageDraw.Draw(layer)
    d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=color, width=width)
    d.ellipse((cx - r * 0.82, cy - r * 0.82, cx + r * 0.82, cy + r * 0.82), outline=(color[0], color[1], color[2], color[3] // 2), width=1)
    # Octagram / sacred geometry
    pts1 = []
    pts2 = []
    for k in range(4):
        ang1 = math.radians(k * 90 + 45)
        ang2 = math.radians(k * 90)
        pts1.append((cx + math.cos(ang1) * r * 0.82, cy + math.sin(ang1) * r * 0.82))
        pts2.append((cx + math.cos(ang2) * r * 0.82, cy + math.sin(ang2) * r * 0.82))
    d.polygon(pts1, outline=(color[0], color[1], color[2], int(color[3] * 0.7)))
    d.polygon(pts2, outline=(color[0], color[1], color[2], int(color[3] * 0.55)))
    for k in range(12):
        ang = math.radians(k * 30)
        x0 = cx + math.cos(ang) * r * 0.84
        y0 = cy + math.sin(ang) * r * 0.84
        x1 = cx + math.cos(ang) * r * 0.99
        y1 = cy + math.sin(ang) * r * 0.99
        d.line([(x0, y0), (x1, y1)], fill=color, width=1)


def make_backdrop(name: str, theme: dict) -> None:
    w, h = 720, 405
    rng = random.Random(theme["seed"])
    base = Image.new("RGBA", (w, h), (10, 8, 14, 255))
    bd = ImageDraw.Draw(base)

    # Vertical atmospheric sky/vault gradient
    top_c = theme["top"]
    mid_c = theme["mid"]
    bot_c = theme["bot"]
    for y in range(h):
        t = y / float(h - 1)
        if t < 0.58:
            u = t / 0.58
            col = tuple(int(top_c[i] + (mid_c[i] - top_c[i]) * u) for i in range(3))
        else:
            u = (t - 0.58) / 0.42
            col = tuple(int(mid_c[i] + (bot_c[i] - mid_c[i]) * u) for i in range(3))
        bd.line([(0, y), (w, y)], fill=(col[0], col[1], col[2], 255))

    # Deep vanishing-point glow on the left (enemy portal side) + subtle warm bastion glow on right
    vx, vy = theme["vanish"]
    base = _draw_radial_glow(base, vx, vy, 270, theme["portal_glow"], 145)
    base = _draw_radial_glow(base, w * 0.84, h * 0.50, 210, theme["bastion_glow"], 95)

    # Sacred rune ring in far background
    rune_layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    _draw_rune_ring(rune_layer, vx, vy, theme["ring_r"], (*theme["accent"], 115), width=2)
    rune_glow = rune_layer.filter(ImageFilter.GaussianBlur(radius=4))
    base = Image.alpha_composite(base, rune_glow)
    base = Image.alpha_composite(base, rune_layer)

    # Perspective floor grid + obsidian stone slab lines
    arch = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ad = ImageDraw.Draw(arch)
    horizon_y = int(h * 0.58)
    ad.rectangle((0, horizon_y, w, h), fill=(theme["floor"][0], theme["floor"][1], theme["floor"][2], 200))
    # Perspective rays on floor
    for i in range(-6, 12):
        bx = i * 95
        ad.line([(vx, horizon_y), (bx, h)], fill=(*theme["accent"], 46), width=1)
    # Perspective horizontal floor joints
    for k in range(1, 9):
        t = (k / 8.0) ** 1.75
        yy = int(horizon_y + (h - horizon_y) * t)
        ad.line([(0, yy), (w, yy)], fill=(*theme["accent"], int(25 + 45 * t)), width=1)

    # Ceiling beams & obsidian pillars receding toward vanishing point
    pillar_xs = theme["pillars"]
    for idx, (px, pw, alpha_mul) in enumerate(pillar_xs):
        shade = int(14 + idx * 3)
        pcol = (shade, int(shade * 0.85), int(shade * 1.15), int(235 * alpha_mul))
        ad.rectangle((px, 0, px + pw, h), fill=pcol)
        # Gilded inlaid vertical rune trim along pillar edges
        edge_a = int(125 * alpha_mul)
        ad.line([(px + 3, 0), (px + 3, h)], fill=(*theme["accent"], edge_a), width=2)
        ad.line([(px + pw - 3, 0), (px + pw - 3, h)], fill=(*theme["accent"], int(edge_a * 0.6)), width=1)
        # Carved neo-Chinese fretwork bands on pillars
        for band_y in (int(h * 0.14), int(h * 0.42), int(h * 0.72)):
            ad.rectangle((px + 5, band_y, px + pw - 5, band_y + 10), outline=(*theme["accent"], int(edge_a * 0.85)), width=1)
            ad.line([(px + 8, band_y + 5), (px + pw - 8, band_y + 5)], fill=(*theme["secondary"], int(edge_a * 0.9)), width=2)

    # Biome-specific mid-ground architectural silhouettes (drawn BEHIND foreground pillars + soft DOF glow)
    mid_arch = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    md = ImageDraw.Draw(mid_arch)
    if name == "bg_furnace":
        for cx, cw, cy in [(235, 64, 152), (445, 78, 128), (595, 56, 160)]:
            md.line([(cx - cw // 3, 0), (cx - cw // 3, cy)], fill=(48, 28, 22, 210), width=4)
            md.line([(cx + cw // 3, 0), (cx + cw // 3, cy)], fill=(48, 28, 22, 210), width=4)
            md.pieslice((cx - cw, cy - cw // 2, cx + cw, cy + cw // 2), 0, 180, fill=(28, 15, 13, 235), outline=(218, 136, 62, 130), width=2)
            md.ellipse((cx - cw + 10, cy - 6, cx + cw - 10, cy + 6), fill=(250, 146, 56, 155))
            base = _draw_radial_glow(base, cx, cy, cw * 1.45, (242, 112, 42), 115)
    elif name == "bg_vault":
        md.arc((w * 0.14, -60, w * 0.86, h * 0.90), 180, 360, fill=(216, 168, 76, 85), width=7)
        md.arc((w * 0.18, -42, w * 0.82, h * 0.86), 180, 360, fill=(72, 218, 148, 75), width=2)
        for ox, oy, oh in [(260, 185, 52), (445, 162, 64), (582, 192, 46)]:
            poly = [(ox, oy - oh), (ox + 14, oy), (ox, oy + oh * 0.55), (ox - 14, oy)]
            md.polygon(poly, fill=(24, 72, 58, 195), outline=(108, 240, 176, 155))
            base = _draw_radial_glow(base, ox, oy, oh * 1.35, (72, 218, 148), 95)
    else:
        for rx in (122, 268, 438, 596):
            md.line([(rx, 0), (rx, 46)], fill=(60, 44, 34, 190), width=2)
            md.rounded_rectangle((rx - 8, 44, rx + 8, 70), radius=4, fill=(185, 52, 68, 200), outline=(228, 178, 86, 175), width=1)
            base = _draw_radial_glow(base, rx, 58, 52, (220, 72, 82), 105)
    base = Image.alpha_composite(base, mid_arch.filter(ImageFilter.GaussianBlur(radius=1.4)))

    base = Image.alpha_composite(base, arch.filter(ImageFilter.GaussianBlur(radius=0.8)))

    # Volumetric light beams + floating embers/motes
    fx = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    fd = ImageDraw.Draw(fx)
    for bx in theme["beams"]:
        poly = [(bx - 26, 0), (bx + 26, 0), (bx + 84, h), (bx - 12, h)]
        fd.polygon(poly, fill=(*theme["beam_col"], 22))
    fx = fx.filter(ImageFilter.GaussianBlur(radius=10))
    base = Image.alpha_composite(base, fx)

    sparks = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    sd = ImageDraw.Draw(sparks)
    for _ in range(72):
        sx = rng.uniform(12, w - 12)
        sy = rng.uniform(16, h - 18)
        sr = rng.uniform(1.0, 2.8)
        col = theme["accent"] if rng.random() < 0.65 else theme["secondary"]
        a = rng.randint(60, 190)
        sd.ellipse((sx - sr, sy - sr, sx + sr, sy + sr), fill=(*col, a))
    base = Image.alpha_composite(base, sparks.filter(ImageFilter.GaussianBlur(radius=0.6)))

    # Soft vignette for crisp combat UI overlay legibility
    vig = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    vd = ImageDraw.Draw(vig)
    for pad in range(0, 68, 4):
        a = int(92 * ((68 - pad) / 68.0) ** 1.8)
        vd.rectangle((pad, pad, w - pad, h - pad), outline=(7, 5, 11, a), width=4)
    base = Image.alpha_composite(base, vig).convert("RGB")
    out_path = ART_DIR / f"{name}.png"
    base.save(out_path, format="PNG", optimize=True)
    print(f"Saved {out_path.name} ({out_path.stat().st_size / 1024:.1f} KB)")


def main() -> None:
    ART_DIR.mkdir(parents=True, exist_ok=True)
    make_agent_portrait()

    themes = {
        "bg_corridor": {
            "seed": 101,
            "top": (12, 16, 26),
            "mid": (20, 29, 40),
            "bot": (11, 13, 19),
            "floor": (14, 16, 24),
            "vanish": (96, 198),
            "portal_glow": (68, 178, 186),
            "bastion_glow": (214, 162, 76),
            "accent": (212, 162, 76),
            "secondary": (196, 62, 78),
            "beam_col": (126, 210, 206),
            "ring_r": 122,
            "pillars": [(18, 38, 0.95), (168, 28, 0.72), (348, 24, 0.60), (528, 32, 0.78), (664, 42, 0.92)],
            "beams": [195, 420, 590],
        },
        "bg_furnace": {
            "seed": 202,
            "top": (22, 11, 13),
            "mid": (44, 21, 16),
            "bot": (18, 9, 10),
            "floor": (24, 12, 11),
            "vanish": (108, 194),
            "portal_glow": (235, 96, 48),
            "bastion_glow": (228, 168, 68),
            "accent": (232, 152, 62),
            "secondary": (226, 66, 56),
            "beam_col": (246, 148, 68),
            "ring_r": 135,
            "pillars": [(12, 42, 0.95), (154, 26, 0.70), (332, 24, 0.62), (512, 30, 0.78), (668, 42, 0.92)],
            "beams": [150, 355, 565],
        },
        "bg_vault": {
            "seed": 303,
            "top": (12, 14, 22),
            "mid": (18, 34, 34),
            "bot": (10, 12, 16),
            "floor": (14, 20, 22),
            "vanish": (104, 192),
            "portal_glow": (70, 216, 147),
            "bastion_glow": (228, 182, 84),
            "accent": (228, 180, 82),
            "secondary": (70, 216, 147),
            "beam_col": (162, 232, 186),
            "ring_r": 146,
            "pillars": [(16, 40, 0.95), (166, 26, 0.72), (350, 22, 0.58), (528, 30, 0.78), (666, 42, 0.94)],
            "beams": [225, 435, 610],
        },
    }
    for name, cfg in themes.items():
        make_backdrop(name, cfg)


if __name__ == "__main__":
    main()
