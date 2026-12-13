#!/usr/bin/env python3
"""
生成 4 张 1280x720「点·线·面」大师级黑白银灰建筑科幻场景图（高质感噪点粉笔/墨尘笔触版）：
- cover_monolith.png : 主界面 16:9 宽屏展示画（巨构弧桥 + 银墨精修代理人 + 十字星芒 + 墨尘飘散）
- bg_corridor.png    : W1-W3 碎星轨道长桥（冷银墨灰巨构，低疲劳高对比）
- bg_furnace.png     : W4-W7 灰烬熔炉断桥（墨黑烟云 + 克制极暗红缝 + 钢架废墟）
- bg_vault.png       : W8-W10+ 深渊星环圣库（巨型断裂星环 + 浮空石碑 + 冷金银芒）
"""
from __future__ import annotations

import math
import random
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter, ImageOps

ART_DIR = Path(__file__).resolve().parent.parent / "assets" / "art"


def draw_star_flare(canvas: Image.Image, cx: float, cy: float, rx: float, ry: float, col: tuple[int, int, int], strength: float = 1.0) -> Image.Image:
    w, h = canvas.size
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for i in range(9, 0, -1):
        f = i / 9.0
        r = max(rx, ry) * 0.20 * f
        a = int(125 * strength * ((1.0 - f) ** 1.8))
        if a > 0:
            d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(col[0], col[1], col[2], a))
    for thick, alpha in [(7, int(34 * strength)), (3, int(105 * strength)), (1, int(250 * strength))]:
        d.line([(cx - rx, cy), (cx + rx, cy)], fill=(col[0], col[1], col[2], alpha), width=thick)
        d.line([(cx, cy - ry), (cx, cy + ry)], fill=(col[0], col[1], col[2], alpha), width=thick)
    d.polygon([
        (cx, cy - ry * 0.42), (cx + 3.5, cy - 3.5), (cx + rx * 0.42, cy), (cx + 3.5, cy + 3.5),
        (cx, cy + ry * 0.42), (cx - 3.5, cy + 3.5), (cx - rx * 0.42, cy), (cx - 3.5, cy - 3.5)
    ], fill=(255, 255, 255, int(235 * strength)))
    glow = layer.filter(ImageFilter.GaussianBlur(radius=4.0))
    return Image.alpha_composite(Image.alpha_composite(canvas, glow), layer)


def make_painterly_noise(w: int, h: int, sigma: float = 42.0, blur: float = 1.6) -> Image.Image:
    small = Image.effect_noise((w // 2, h // 2), sigma).resize((w, h), Image.Resampling.BICUBIC)
    if blur > 0:
        small = small.filter(ImageFilter.GaussianBlur(radius=blur))
    return small


def paint_atmospheric_plume(w: int, h: int, rng: random.Random, col: tuple[int, int, int], max_a: int) -> Image.Image:
    mask = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(mask)
    # Dramatic diagonal light cloud sweeping from left-center rift to upper-right (master reference composition!)
    for (cx, cy, rx, ry, wgt) in [
        (310, 390, 290, 130, 1.0),
        (560, 330, 320, 150, 0.95),
        (880, 220, 300, 165, 0.85),
        (1140, 110, 280, 190, 0.9),
    ]:
        for _ in range(24):
            ox = cx + rng.gauss(0, rx * 0.40)
            oy = cy + rng.gauss(0, ry * 0.35)
            r = rng.uniform(rx * 0.16, rx * 0.46)
            a = int(max_a * wgt * rng.uniform(0.14, 0.34))
            d.ellipse((ox - r, oy - r * 0.58, ox + r, oy + r * 0.58), fill=min(255, a))
    mask = mask.filter(ImageFilter.GaussianBlur(radius=30))
    # Modulate cloud with gritty painterly noise so it feels like textured chalk/ash mist!
    noise = make_painterly_noise(w, h, sigma=58.0, blur=3.2)
    mask = ImageChops.multiply(mask, ImageEnhance.Contrast(noise).enhance(1.5))
    solid = Image.new("RGBA", (w, h), (*col, 255))
    solid.putalpha(mask)
    return solid


def paint_fractured_monolith_planet(w: int, h: int, rng: random.Random, cx: float, cy: float, radius: float, rim_col: tuple[int, int, int]) -> Image.Image:
    mask = Image.new("L", (w, h), 0)
    md = ImageDraw.Draw(mask)
    pts = []
    for k in range(120):
        ang = (k / 120.0) * math.tau
        jag = 1.0 + 0.032 * math.sin(ang * 7.0) + 0.018 * math.cos(ang * 17.0) + rng.uniform(-0.01, 0.01)
        if -0.5 < math.atan2(math.sin(ang), math.cos(ang)) < 0.72:
            jag -= 0.085 * math.cos((ang - 0.1) * 2.2) ** 2
        pts.append((cx + math.cos(ang) * radius * jag, cy + math.sin(ang) * radius * jag))
    md.polygon(pts, fill=255)

    # Gritty rock texture via multi-scale noise + dramatic rim lighting (NO cartoon oval spots!)
    rock = Image.new("L", (w, h), 14)
    n1 = make_painterly_noise(w, h, sigma=65.0, blur=2.2)
    n2 = make_painterly_noise(w, h, sigma=85.0, blur=0.5)
    rock = ImageChops.add(ImageChops.multiply(n1, Image.new("L", (w, h), 78)), ImageChops.multiply(n2, Image.new("L", (w, h), 38)))
    rock = ImageEnhance.Contrast(rock).enhance(1.85)

    # Rim crescent shading (bright right edge, pitch obsidian left core)
    shade = Image.new("L", (w, h), 16)
    sd = ImageDraw.Draw(shade)
    for step in range(28, 0, -1):
        frac = step / 28.0
        off_x = radius * 0.24 * (1.0 - frac)
        val = int(16 + 215 * ((1.0 - frac) ** 2.6))
        sd.ellipse((cx - radius + off_x, cy - radius * 0.96, cx + radius * 1.02, cy + radius * 0.96), outline=val, width=6)
    shade = shade.filter(ImageFilter.GaussianBlur(radius=6.0))
    lit = ImageChops.screen(ImageChops.multiply(rock, Image.new("L", (w, h), 140)), shade)
    lit = ImageChops.multiply(lit, mask)

    planet = ImageOps.colorize(lit, black="#07080a", mid="#3b414d", white="#%02x%02x%02x" % rim_col).convert("RGBA")
    planet.putalpha(mask.filter(ImageFilter.GaussianBlur(radius=0.8)))
    return planet


def paint_megastructure_causeway(w: int, h: int, rng: random.Random, accent: tuple[int, int, int]) -> Image.Image:
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    # Sweeping orbital superstructure ring arcs
    for k in range(18):
        pad = k * 7
        alpha = max(10, 125 - k * 6)
        v = max(45, 200 - k * 7)
        d.arc((w * 0.04 - pad, h * 0.28 - pad * 0.4, w * 1.18 + pad, h * 0.94 + pad * 0.4),
              186, 354, fill=(v, v + 4, v + 10, alpha), width=2 if k % 4 == 0 else 1)

    # Monumental architectural causeway deck (clean dark plane for crisp enemy silhouettes!)
    y_left = int(h * 0.58)
    y_right = int(h * 0.65)
    d.polygon([(-10, y_left), (w + 10, y_right), (w + 10, h + 10), (-10, h + 10)], fill=(11, 13, 17, 248))
    # Slanted recessed steel wall side below bridge edge
    d.polygon([(-10, y_left), (w + 10, y_right), (w + 10, y_right + 18), (-10, y_left + 16)], fill=(34, 39, 48, 235))
    # Razor-bright top edge rim highlight
    d.line([(0, y_left), (w, y_right)], fill=(228, 234, 244, 195), width=2)
    d.line([(0, y_left + 16), (w, y_right + 18)], fill=(108, 118, 136, 120), width=1)

    # Deep structural ribs & sparse pinpoint architectural deck lights (clean, restrained!)
    for idx, x in enumerate(range(24, w, 96)):
        frac = x / float(w)
        yt = int(y_left + (y_right - y_left) * frac)
        d.line([(x, yt + 16), (x - 44, h)], fill=(36, 42, 52, 145), width=2)
        d.line([(x + 6, yt + 18), (x - 32, h)], fill=(190, 200, 214, 36), width=1)
        # Subtle horizon lane-guide slit lights
        for j in range(3):
            lx = x + j * 24 + rng.randint(0, 6)
            ly = yt + 4 + rng.randint(0, 8)
            d.rectangle((lx, ly, lx + 6, ly + 2), fill=(*accent, rng.randint(95, 195)))

    # Crisp perspective travel lane lines across the deck
    for t in (0.28, 0.56, 0.84):
        yy0 = int(y_left + 16 + (h - y_left - 16) * t)
        yy1 = int(y_right + 18 + (h - y_right - 18) * t)
        d.line([(0, yy0), (w, yy1)], fill=(195, 205, 220, int(18 + 24 * t)), width=1)
    return layer


def paint_ink_debris_and_dust(w: int, h: int, rng: random.Random, accent: tuple[int, int, int], count: int = 340) -> Image.Image:
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    # Fine architectural sightlines (vertical + sweeping diagonal)
    d.line([(int(w * 0.11), 0), (int(w * 0.11), h)], fill=(235, 242, 252, 46), width=1)
    d.line([(int(w * 0.88), 0), (int(w * 0.88), h)], fill=(235, 242, 252, 34), width=1)

    # Floating dark jagged rock/metal shards + sweeping ash dust storm ("点")
    for i in range(count):
        if i < 20:
            x = rng.uniform(w * 0.14, w * 0.86)
            y = rng.uniform(h * 0.06, h * 0.54)
            sz = rng.uniform(5, 18)
            pts = [(x + math.cos(k * 1.25 + rng.uniform(-0.3, 0.3)) * sz * rng.uniform(0.45, 1.15),
                    y + math.sin(k * 1.25 + rng.uniform(-0.3, 0.3)) * sz * rng.uniform(0.45, 1.15)) for k in range(5)]
            shade = rng.randint(12, 34)
            d.polygon(pts, fill=(shade, shade + 2, shade + 4, rng.randint(195, 245)), outline=(215, 222, 232, 65))
        else:
            # Diagonal concentration band matching the ash plume!
            u = rng.random()
            x = u * w
            y = h * (0.64 - 0.44 * u) + rng.gauss(0, h * 0.22)
            if y < 0 or y > h:
                continue
            r = rng.uniform(0.6, 2.1)
            col = accent if rng.random() < 0.12 else (232, 238, 246)
            a = rng.randint(45, 210)
            d.ellipse((x - r, y - r, x + r, y + r), fill=(*col, a))
    return layer


def build_scene(name: str, cfg: dict) -> Image.Image:
    w, h = 1280, 720
    rng = random.Random(cfg["seed"])
    base = Image.new("RGBA", (w, h), (*cfg["grad_dark"], 255))
    bd = ImageDraw.Draw(base)
    tl, br = cfg["grad_dark"], cfg["grad_light"]
    for y in range(h):
        ty = y / float(h - 1)
        c = tuple(max(4, min(245, int(tl[i] + (br[i] - tl[i]) * (1.0 - abs(ty - 0.34) * 1.15)))) for i in range(3))
        bd.line([(0, y), (w, y)], fill=(*c, 255))

    base = Image.alpha_composite(base, paint_atmospheric_plume(w, h, rng, cfg["cloud_col"], cfg["cloud_alpha"]))
    base = Image.alpha_composite(base, paint_fractured_monolith_planet(w, h, rng, cfg["planet"][0], cfg["planet"][1], cfg["planet"][2], cfg["rim_col"]))
    base = Image.alpha_composite(base, paint_megastructure_causeway(w, h, rng, cfg["accent"]))
    base = Image.alpha_composite(base, paint_ink_debris_and_dust(w, h, rng, cfg["accent"], cfg.get("debris", 340)))

    for (fx, fy, rx, ry, col, strength) in cfg["flares"]:
        base = draw_star_flare(base, fx, fy, rx, ry, col, strength)

    # Subtle overall film-grain micro-texture for editorial ink feel
    grain = Image.effect_noise((w, h), 14.0).convert("RGB")
    base_rgb = Image.blend(base.convert("RGB"), grain, 0.032)

    if name:
        p = ART_DIR / f"{name}.png"
        base_rgb.save(p, format="PNG", optimize=True)
        print(f"Saved {p.name} ({p.stat().st_size / 1024:.1f} KB)")
    return base_rgb.convert("RGBA")


def build_hub_cover() -> None:
    base = build_scene("", {
        "seed": 909,
        "grad_dark": (7, 8, 11),
        "grad_light": (34, 38, 46),
        "cloud_col": (224, 232, 242),
        "cloud_alpha": 190,
        "planet": (110, 290, 310),
        "rim_col": (232, 238, 248),
        "accent": (236, 242, 250),
        "debris": 380,
        "flares": [
            (116, 224, 155, 220, (255, 255, 255), 0.95),
            (1124, 114, 78, 102, (238, 244, 252), 0.65),
        ],
    })
    src_path = ART_DIR / "cover_workshop.png"
    if src_path.exists():
        with Image.open(src_path) as raw:
            raw = raw.convert("RGB")
            # Crop slightly tighter horizontally to remove the straight outer doorway frame lines!
            raw = raw.crop((54, 0, 486, 810))
            gray = ImageOps.grayscale(raw)
            gray = ImageEnhance.Contrast(gray).enhance(1.36)
            mono = ImageOps.colorize(gray, black="#06070a", mid="#7b8699", white="#f5f8fc").convert("RGBA")
            mono = mono.resize((360, 675), Image.Resampling.LANCZOS)
            mw, mh = mono.size
            mask = Image.new("L", (mw, mh), 0)
            md = ImageDraw.Draw(mask)
            md.ellipse((34, 14, mw - 34, mh - 12), fill=235)
            mask = mask.filter(ImageFilter.GaussianBlur(radius=38))
            mono.putalpha(mask)
            # Clean diagonal horizon line behind her, NOT cutting over her face/chest!
            ld = ImageDraw.Draw(base)
            ld.line([(116, 224), (240, 238)], fill=(248, 252, 255, 220), width=2)
            base.alpha_composite(mono, dest=(220, 40))

    # Smooth right-side obsidian editorial wash for ultra-crisp HUB controls
    w, h = base.size
    shade = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shade)
    for x in range(int(w * 0.44), w):
        t = max(0.0, (x - w * 0.44) / (w * 0.56))
        a = int(218 * (t ** 1.12))
        sd.line([(x, 0), (x, h)], fill=(7, 8, 11, a))
    base = Image.alpha_composite(base, shade).convert("RGB")
    out_p = ART_DIR / "cover_monolith.png"
    base.save(out_p, format="PNG", optimize=True)
    print(f"Saved {out_p.name} ({out_p.stat().st_size / 1024:.1f} KB)")


def main() -> None:
    ART_DIR.mkdir(parents=True, exist_ok=True)
    scenes = {
        "bg_corridor": {
            "seed": 1101,
            "grad_dark": (7, 8, 11),
            "grad_light": (32, 37, 45),
            "cloud_col": (212, 222, 236),
            "cloud_alpha": 165,
            "planet": (84, 275, 295),
            "rim_col": (228, 236, 246),
            "accent": (220, 232, 246),
            "debris": 320,
            "flares": [
                (94, 212, 140, 195, (255, 255, 255), 0.90),
                (1080, 124, 68, 90, (230, 238, 250), 0.52),
            ],
        },
        "bg_furnace": {
            "seed": 2202,
            "grad_dark": (9, 8, 10),
            "grad_light": (36, 27, 29),
            "cloud_col": (205, 192, 194),
            "cloud_alpha": 150,
            "planet": (96, 285, 305),
            "rim_col": (232, 184, 188),
            "accent": (224, 68, 82),
            "debris": 340,
            "flares": [
                (112, 240, 135, 180, (255, 234, 238), 0.86),
                (890, 144, 64, 84, (224, 64, 78), 0.65),
            ],
        },
        "bg_vault": {
            "seed": 3303,
            "grad_dark": (7, 8, 11),
            "grad_light": (34, 34, 39),
            "cloud_col": (226, 220, 206),
            "cloud_alpha": 165,
            "planet": (90, 265, 310),
            "rim_col": (238, 226, 198),
            "accent": (216, 196, 152),
            "debris": 360,
            "flares": [
                (102, 204, 150, 205, (255, 252, 244), 0.92),
                (1040, 116, 80, 108, (236, 222, 186), 0.65),
            ],
        },
    }
    for name, cfg in scenes.items():
        build_scene(name, cfg)
    build_hub_cover()


if __name__ == "__main__":
    main()
