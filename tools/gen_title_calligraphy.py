"""Generate wind-and-snow harmonized metallic-frost British calligraphic italic logos.

Uses Windows KUNSTLER.TTF (ultra-slender British Copperplate calligraphic italic) with:
- 2x supersampling for razor-sharp hairlines + sculpted downstrokes
- Brushed cold platinum-silver -> frosted glacier-cobalt -> deep sapphire-Klein gradient
- Diagonal liquid-chrome specular sheen + fine analog print/ice grain
- Subtle wind-swept trailing frost dust on upper-right swashes
- Delicate sparse crystalline glints (never neon or heavy)

Outputs:
- assets/art/title_runeline_italic.png (1600x480 RGBA)
- assets/art/home_title_emblem.png     (760x260 RGBA)
"""
from __future__ import annotations

import math
import random
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = Path(r"E:\Godot\runeline-extraction")
ART_DIR = ROOT / "assets" / "art"
SCRATCH_DIR = Path(
    r"C:\Users\dl\.gemini\antigravity\brain\bde599f8-9690-4b78-8a75-dc4f47e005a5\scratch"
)

FONT_CALLIG = r"C:\Windows\Fonts\KUNSTLER.TTF"
FONT_SUB_IT = r"C:\Windows\Fonts\BELLI.TTF"
FONT_CN = str(ROOT / "assets" / "fonts" / "DeskSansSC.ttf")


def _draw_spaced_text(
    draw: ImageDraw.ImageDraw,
    center_x: float,
    y: float,
    text: str,
    font: ImageFont.FreeTypeFont,
    tracking: float,
    fill: int,
) -> tuple[float, float]:
    widths = [draw.textlength(ch, font=font) for ch in text]
    total = sum(widths) + tracking * max(0, len(text) - 1)
    x = center_x - total * 0.5
    for ch, w in zip(text, widths):
        draw.text((x, y), ch, font=font, fill=fill)
        x += w + tracking
    return center_x - total * 0.5, center_x + total * 0.5


def _metallic_frost_fill(
    mask_img: Image.Image,
    seed: int = 42,
    strength_klein: float = 1.0,
) -> Image.Image:
    """Colorize an alpha glyph mask with brushed glacial silver-cobalt metallic foil + micro-grain."""
    w, h = mask_img.size
    a = np.asarray(mask_img, dtype=np.float32) / 255.0

    # Locate tight glyph bounds for accurate vertical & diagonal metallic shading
    ys, xs = np.nonzero(a > 0.05)
    if len(ys) == 0:
        return Image.new("RGBA", (w, h), (0, 0, 0, 0))
    y0, y1 = float(ys.min()), float(max(ys.max(), ys.min() + 1))
    x0, x1 = float(xs.min()), float(max(xs.max(), xs.min() + 1))

    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    ny = np.clip((yy - y0) / (y1 - y0), 0.0, 1.0)
    nx = np.clip((xx - x0) / (x1 - x0), 0.0, 1.0)

    # Smooth frost-metallic vertical + slight diagonal palette:
    # top wind-lit silver-ice -> mid frosted glacial blue -> lower deep steel-cobalt + surgical Klein resonance
    t = np.clip(ny * 0.78 + (1.0 - nx) * 0.22, 0.0, 1.0)

    # 4-stop refined winter-metal palette (harmonizes with snow, chrome & Klein Blue)
    # 0.00: cold frosted platinum-ice   (174, 198, 228)
    # 0.34: glacial silver-cobalt       ( 96, 134, 198)
    # 0.70: deep winter steel-sapphire  ( 32,  66, 158)
    # 1.00: abyssal frost-indigo        ( 16,  34,  98)
    stops = np.array([0.0, 0.34, 0.70, 1.0], dtype=np.float32)
    cols = np.array(
        [
            [174.0, 198.0, 228.0],
            [94.0, 132.0, 198.0],
            [30.0, 64.0, 162.0],
            [16.0, 34.0, 102.0],
        ],
        dtype=np.float32,
    )

    rgb = np.zeros((h, w, 3), dtype=np.float32)
    for c in range(3):
        rgb[:, :, c] = np.interp(t, stops, cols[:, c])

    # Subtle surgical Klein-Blue chromatic core along lower-middle curve
    klein_band = np.exp(-((ny - 0.62) / 0.20) ** 2) * (0.24 * strength_klein)
    rgb[:, :, 0] = rgb[:, :, 0] * (1.0 - klein_band) + 20.0 * klein_band
    rgb[:, :, 1] = rgb[:, :, 1] * (1.0 - klein_band) + 52.0 * klein_band
    rgb[:, :, 2] = rgb[:, :, 2] * (1.0 - klein_band) + 235.0 * klein_band

    # Anisotropic brushed liquid-chrome sheen streaks (slanted with italic wind angle ~24 deg)
    diag = nx * 1.15 - ny * 0.55
    sheen1 = np.exp(-((diag - 0.22) / 0.085) ** 2) * 0.42
    sheen2 = np.exp(-((diag - 0.68) / 0.075) ** 2) * 0.34
    rim_top = np.clip((0.28 - ny) / 0.28, 0.0, 1.0) ** 1.8 * 0.30
    sheen = np.clip(sheen1 + sheen2 + rim_top, 0.0, 0.72)

    chrome_hi = np.array([232.0, 241.0, 252.0], dtype=np.float32)
    for c in range(3):
        rgb[:, :, c] = rgb[:, :, c] * (1.0 - sheen) + chrome_hi[c] * sheen

    # Fine analog printmaking / frost-crystal micro-grain inside strokes
    rng = np.random.default_rng(seed)
    grain = rng.normal(0.0, 9.5, size=(h, w)).astype(np.float32)
    # Light directional brush micro-streaks
    brush = rng.normal(0.0, 4.5, size=(h, 1)).astype(np.float32)
    for c in range(3):
        rgb[:, :, c] = np.clip(rgb[:, :, c] + grain + brush, 0.0, 255.0)

    # Subtle wind-mist frost softening on the outermost upper-right trailing tips
    wind_fade = np.clip((nx - 0.84) / 0.22, 0.0, 1.0) * np.clip((0.45 - ny) / 0.45, 0.0, 1.0)
    a_out = a * (1.0 - 0.24 * wind_fade)

    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    rgba[:, :, :3] = rgb.astype(np.uint8)
    rgba[:, :, 3] = np.clip(a_out * 255.0, 0.0, 255.0).astype(np.uint8)
    return Image.fromarray(rgba, mode="RGBA")


def _draw_sharp_glint(
    canvas: Image.Image,
    cx: float,
    cy: float,
    radius: float,
    tint: tuple[int, int, int],
    alpha: int,
) -> None:
    """Draw a razor-fine crystalline 4-point cold-silver spark with zero murky halo."""
    overlay = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(overlay)

    # Razor-slender 4-point diamond star (tilted slightly with wind italic angle)
    ang = math.radians(15.0)
    ca, sa = math.cos(ang), math.sin(ang)
    # Crisp outer glacial-cobalt micro-edge (1px precision, zero smudge)
    outer = [
        (0.0, -radius * 1.15),
        (radius * 0.14, -radius * 0.14),
        (radius * 0.85, 0.0),
        (radius * 0.14, radius * 0.14),
        (0.0, radius * 1.15),
        (-radius * 0.14, radius * 0.14),
        (-radius * 0.85, 0.0),
        (-radius * 0.14, -radius * 0.14),
    ]
    pts_o = [(cx + px * ca - py * sa, cy + px * sa + py * ca) for px, py in outer]
    d.polygon(pts_o, fill=(tint[0], tint[1], tint[2], int(alpha * 0.72)))

    # Pure white crystalline core
    inner = [(px * 0.72, py * 0.72) for px, py in outer]
    pts_i = [(cx + px * ca - py * sa, cy + px * sa + py * ca) for px, py in inner]
    d.polygon(pts_i, fill=(252, 254, 255, min(255, alpha + 25)))
    canvas.alpha_composite(overlay)


def _add_wind_frost_dust(
    canvas: Image.Image,
    glyph_mask: Image.Image,
    seed: int,
    glint_count: int = 11,
    dust_count: int = 85,
) -> None:
    """Add sparse cold-silver glints anchored on strokes + delicate wind-sheared snow dust."""
    w, h = canvas.size
    a = np.asarray(glyph_mask, dtype=np.uint8)
    ys, xs = np.nonzero(a > 120)
    if len(xs) == 0:
        return

    rng = random.Random(seed)
    # 1. Fine wind-sheared frost dust drifting subtly off the italic right slant
    dust_layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    dd = ImageDraw.Draw(dust_layer)
    for _ in range(dust_count):
        idx = rng.randrange(len(xs))
        bx, by = float(xs[idx]), float(ys[idx])
        # Drift slightly along wind vector (+right, -up)
        drift = rng.uniform(2.0, 58.0) ** 1.05
        px = bx + drift * rng.uniform(0.75, 1.35)
        py = by - drift * rng.uniform(0.10, 0.36) + rng.uniform(-10.0, 10.0)
        if not (2 <= px < w - 2 and 2 <= py < h - 2):
            continue
        r = rng.uniform(0.6, 1.8)
        al = int(rng.uniform(40, 145) * max(0.2, 1.0 - drift / 75.0))
        col = rng.choice([(135, 170, 224), (176, 202, 238), (94, 134, 212), (226, 238, 252)])
        dd.ellipse((px - r, py - r, px + r, py + r), fill=(col[0], col[1], col[2], al))
    canvas.alpha_composite(dust_layer)

    # 2. Sparse cold-platinum crystalline sparkles well-spaced across strokes
    chosen: list[tuple[float, float]] = []
    min_dist = w * 0.065
    attempts = 0
    while len(chosen) < glint_count and attempts < 600:
        attempts += 1
        idx = rng.randrange(len(xs))
        gx, gy = float(xs[idx]), float(ys[idx])
        if all(math.hypot(gx - ox, gy - oy) > min_dist for ox, oy in chosen):
            chosen.append((gx, gy))
            rad = rng.uniform(w * 0.0038, w * 0.0078)
            tint = rng.choice([(82, 128, 218), (118, 158, 232), (48, 92, 224)])
            _draw_sharp_glint(canvas, gx, gy, rad, tint, rng.randint(185, 240))


def _render_hero_title() -> Image.Image:
    # 2x supersampled canvas for surgical hairline sharpness
    W, H = 3200, 960
    canvas = Image.new("RGBA", (W, H), (0, 0, 0, 0))

    # Build main calligraphic mask in KUNSTLER.TTF
    mask = Image.new("L", (W, H), 0)
    md = ImageDraw.Draw(mask)
    f_main = ImageFont.truetype(FONT_CALLIG, 540)
    text = "RuneLine"
    bbox = md.textbbox((0, 0), text, font=f_main)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    tx = (W - tw) * 0.5 - bbox[0]
    ty = H * 0.42 - th * 0.5 - bbox[1]
    md.text((tx, ty), text, font=f_main, fill=255)

    # Subtle 1px hairline reinforcement so slender Copperplate upstrokes stay razor-clean at 1x
    mask_support = mask.filter(ImageFilter.MaxFilter(3))
    mask_combined = ImageChops.lighter(
        mask,
        mask_support.point(lambda p: int(p * 0.58)),
    )

    # Soft icy engraved shadow offset gently (cool pale ice-slate, NOT dark drop shadow)
    shadow_alpha = mask_combined.filter(ImageFilter.GaussianBlur(radius=9.0))
    shadow = Image.new("RGBA", (W, H), (118, 152, 212, 0))
    shadow.putalpha(shadow_alpha.point(lambda p: int(p * 0.24)))
    canvas.alpha_composite(shadow, (5, 7))

    # Main brushed silver-glacial cobalt metallic glyph
    glyph_rgba = _metallic_frost_fill(mask_combined, seed=108, strength_klein=1.0)
    canvas.alpha_composite(glyph_rgba)

    # Delicate hairline frost rule with faceted chrome-blue center diamond
    rule_y = int(ty + bbox[3] + 54)
    rule_w = int(tw * 0.68)
    rx0, rx1 = int((W - rule_w) * 0.5), int((W + rule_w) * 0.5)
    rule_layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    rd = ImageDraw.Draw(rule_layer)
    for x in range(rx0, rx1):
        u = abs((x - W * 0.5) / (rule_w * 0.5))
        al = int(175 * max(0.0, (1.0 - u * u)) ** 1.35)
        if abs(x - W * 0.5) < 26:
            al = 0
        rd.rectangle((x, rule_y - 1, x, rule_y + 1), fill=(72, 108, 178, al))
    # Tiny crisp diamond centerpiece
    cx = W * 0.5
    rd.polygon(
        [(cx, rule_y - 11), (cx + 18, rule_y), (cx, rule_y + 11), (cx - 18, rule_y)],
        fill=(38, 76, 186, 225),
    )
    rd.polygon(
        [(cx, rule_y - 5), (cx + 8, rule_y), (cx, rule_y + 5), (cx - 8, rule_y)],
        fill=(224, 238, 255, 245),
    )
    canvas.alpha_composite(rule_layer)

    # Spaced Bell Italic subtitle: "Abyssal Extraction"
    sub_mask = Image.new("L", (W, H), 0)
    sd = ImageDraw.Draw(sub_mask)
    f_sub = ImageFont.truetype(FONT_SUB_IT, 98)
    _draw_spaced_text(sd, W * 0.5, rule_y + 32, "Abyssal Extraction", f_sub, 22.0, 255)
    sub_rgba = _metallic_frost_fill(sub_mask, seed=209, strength_klein=0.65)
    # Slightly lighter, refined slate-ice presence for subtitle
    sa = sub_rgba.getchannel("A").point(lambda p: int(p * 0.84))
    sub_rgba.putalpha(sa)
    canvas.alpha_composite(sub_rgba)

    # Add wind-sheared frost dust + sparse crystalline cold-silver glints
    _add_wind_frost_dust(canvas, mask_combined, seed=712, glint_count=10, dust_count=110)

    return canvas.resize((1600, 480), Image.Resampling.LANCZOS)


def _render_home_emblem() -> Image.Image:
    # 2x supersampled floating Home emblem (bottom-left over snow-white topographic canvas)
    W, H = 1520, 520
    canvas = Image.new("RGBA", (W, H), (0, 0, 0, 0))

    mask = Image.new("L", (W, H), 0)
    md = ImageDraw.Draw(mask)
    f_main = ImageFont.truetype(FONT_CALLIG, 310)
    text = "RuneLine"
    bbox = md.textbbox((0, 0), text, font=f_main)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    tx = (W - tw) * 0.5 - bbox[0]
    ty = 36 - bbox[1]
    md.text((tx, ty), text, font=f_main, fill=255)

    mask_support = mask.filter(ImageFilter.MaxFilter(3))
    mask_combined = ImageChops.lighter(mask, mask_support.point(lambda p: int(p * 0.65)))

    shadow_alpha = mask_combined.filter(ImageFilter.GaussianBlur(radius=6.0))
    shadow = Image.new("RGBA", (W, H), (110, 140, 198, 0))
    shadow.putalpha(shadow_alpha.point(lambda p: int(p * 0.22)))
    canvas.alpha_composite(shadow, (3, 4))

    glyph_rgba = _metallic_frost_fill(mask_combined, seed=314, strength_klein=1.0)
    canvas.alpha_composite(glyph_rgba)

    rule_y = int(ty + bbox[3] + 28)
    rule_w = int(tw * 0.78)
    rx0, rx1 = int((W - rule_w) * 0.5), int((W + rule_w) * 0.5)
    rl = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    rd = ImageDraw.Draw(rl)
    for x in range(rx0, rx1):
        u = abs((x - W * 0.5) / (rule_w * 0.5))
        al = int(170 * max(0.0, 1.0 - u * u) ** 1.3)
        rd.rectangle((x, rule_y, x, rule_y + 2), fill=(58, 92, 168, al))
    canvas.alpha_composite(rl)

    # English subtitle
    sub_mask = Image.new("L", (W, H), 0)
    sd = ImageDraw.Draw(sub_mask)
    f_sub = ImageFont.truetype(FONT_SUB_IT, 56)
    _draw_spaced_text(sd, W * 0.5, rule_y + 20, "Abyssal Extraction", f_sub, 14.0, 255)
    sub_rgba = _metallic_frost_fill(sub_mask, seed=415, strength_klein=0.55)
    sub_rgba.putalpha(sub_rgba.getchannel("A").point(lambda p: int(p * 0.85)))
    canvas.alpha_composite(sub_rgba)

    # Chinese title in crisp archival metallic dark-slate
    cn_mask = Image.new("L", (W, H), 0)
    cd = ImageDraw.Draw(cn_mask)
    f_cn = ImageFont.truetype(FONT_CN, 62)
    _draw_spaced_text(cd, W * 0.5, rule_y + 98, "灵纹产线 · 深渊撤离", f_cn, 18.0, 255)
    cn_rgba = _metallic_frost_fill(cn_mask, seed=516, strength_klein=0.45)
    canvas.alpha_composite(cn_rgba)

    _add_wind_frost_dust(canvas, mask_combined, seed=821, glint_count=6, dust_count=40)
    return canvas.resize((760, 260), Image.Resampling.LANCZOS)


def main() -> None:
    ART_DIR.mkdir(parents=True, exist_ok=True)
    SCRATCH_DIR.mkdir(parents=True, exist_ok=True)

    hero = _render_hero_title()
    hero_path = ART_DIR / "title_runeline_italic.png"
    hero.save(hero_path, "PNG", optimize=True)
    print("Saved:", hero_path, hero.size)

    emblem = _render_home_emblem()
    emblem_path = ART_DIR / "home_title_emblem.png"
    emblem.save(emblem_path, "PNG", optimize=True)
    print("Saved:", emblem_path, emblem.size)

    # Preview both on snow-white archival paper for visual QC
    bg = Image.new("RGB", (1600, 760), (247, 248, 252))
    bg.paste(hero, (0, 20), hero)
    bg.paste(emblem, (420, 490), emblem)
    prev = SCRATCH_DIR / "preview_title_frost_v2.png"
    bg.save(prev, "PNG")
    print("Preview:", prev)


if __name__ == "__main__":
    main()
