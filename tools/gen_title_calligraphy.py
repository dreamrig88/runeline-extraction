#!/usr/bin/env python3
"""
生成首屏与主页专用的「英式花斜体 · 渐变蓝 · 微量闪粉」透明底高清标题图：
- assets/art/title_runeline_italic.png : 1600x460 透明底 2x 超清首屏主标题（纯正英式花斜体 Vivaldi Italic + 深克莱因蓝至冰天蓝丝滑渐变 + 细腻微闪星粉）
- assets/art/home_title_emblem.png     : 760x220 透明底主页左下角悬浮艺术徽标（去沉重边框，直接浮于雪原画幅之上）
"""
from __future__ import annotations

import math
import random
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ART_DIR = Path(__file__).resolve().parent.parent / "assets" / "art"
FONT_VIVALDI = Path("C:/Windows/Fonts/VIVALDII.TTF")
FONT_BELL_I = Path("C:/Windows/Fonts/BELLI.TTF")
FONT_CN = Path(__file__).resolve().parent.parent / "assets" / "fonts" / "DeskSansSC.ttf"


def make_blue_gradient(w: int, h: int) -> Image.Image:
    """Rich multi-stop sapphire -> Klein Blue -> ice cerulean vertical/diagonal gradient."""
    grad = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = grad.load()
    # Top light ice-cerulean -> mid vivid Klein blue -> bottom deep royal ultramarine
    stops = [
        (0.00, (148, 206, 255)),
        (0.28, (64, 132, 255)),
        (0.62, (20, 52, 252)),
        (1.00, (9, 24, 148)),
    ]
    for y in range(h):
        ty = y / float(max(1, h - 1))
        for x in range(w):
            tx = x / float(max(1, w - 1))
            t = max(0.0, min(1.0, ty * 0.78 + tx * 0.22))
            c = stops[-1][1]
            for i in range(len(stops) - 1):
                t0, c0 = stops[i]
                t1, c1 = stops[i + 1]
                if t0 <= t <= t1:
                    u = (t - t0) / max(1e-5, t1 - t0)
                    c = tuple(int(c0[k] + (c1[k] - c0[k]) * u) for k in range(3))
                    break
            px[x, y] = (*c, 255)
    return grad


def draw_glitter_specks(canvas: Image.Image, alpha_mask: Image.Image, seed: int, count: int = 85) -> Image.Image:
    """Restrained sparkling silver-white & pale-ice glitter powder resting delicately on/near strokes."""
    rng = random.Random(seed)
    w, h = canvas.size
    m_px = alpha_mask.load()
    glitter = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glitter)

    placed = 0
    attempts = 0
    while placed < count and attempts < count * 50:
        attempts += 1
        x = rng.randint(40, w - 41)
        y = rng.randint(25, h - 26)
        a = m_px[x, y]
        if a < 145:
            continue
        placed += 1
        kind = rng.random()
        if kind < 0.16:
            # Tiny crisp 4-point diamond star glint (少量高光闪点)
            rx = rng.uniform(7.0, 14.0)
            ry = rx * rng.uniform(0.85, 1.25)
            col = (242, 250, 255, rng.randint(185, 245))
            gd.polygon([
                (x, y - ry), (x + 1.5, y - 1.5), (x + rx, y), (x + 1.5, y + 1.5),
                (x, y + ry), (x - 1.5, y + 1.5), (x - rx, y), (x - 1.5, y - 1.5)
            ], fill=col)
            gd.ellipse((x - 2, y - 2, x + 2, y + 2), fill=(255, 255, 255, 255))
        elif kind < 0.55:
            # Fine metallic silver-blue glitter grain inside stroke
            r = rng.uniform(1.0, 2.4)
            col = (218, 240, 255, rng.randint(150, 240)) if rng.random() < 0.7 else (255, 255, 255, rng.randint(190, 255))
            gd.ellipse((x - r, y - r, x + r, y + r), fill=col)
        else:
            # Subtle micro sparkle fleck drifting just 2-12px off the stroke edge
            ox = x + rng.uniform(-14, 14)
            oy = y + rng.uniform(-14, 14)
            r = rng.uniform(0.9, 1.9)
            gd.ellipse((ox - r, oy - r, ox + r, oy + r), fill=(112, 168, 255, rng.randint(95, 195)))

    glow = glitter.filter(ImageFilter.GaussianBlur(radius=1.6))
    out = Image.alpha_composite(canvas, glow)
    return Image.alpha_composite(out, glitter)


def render_calligraphy_logo(out_path: Path, size: tuple[int, int], main_pt: int, sub_pt: int, cn_pt: int, include_cn: bool = False) -> None:
    w, h = size
    mask = Image.new("L", (w, h), 0)
    md = ImageDraw.Draw(mask)

    f_main = ImageFont.truetype(str(FONT_VIVALDI), main_pt)
    text_main = "RuneLine"
    bb = md.textbbox((0, 0), text_main, font=f_main)
    tw, th = bb[2] - bb[0], bb[3] - bb[1]
    tx = (w - tw) // 2 - bb[0]
    ty = int(h * 0.44) - th // 2 - bb[1]
    md.text((tx, ty), text_main, fill=255, font=f_main)

    # Delicate fine calligraphic ornamental flourish rule below main script
    line_y = ty + bb[3] + int(h * 0.05)
    cx = w // 2
    half_l = int(tw * 0.42)
    md.line([(cx - half_l, line_y), (cx - 26, line_y)], fill=185, width=2)
    md.line([(cx + 26, line_y), (cx + half_l, line_y)], fill=185, width=2)
    # Tiny diamond filigree centerpiece
    md.polygon([(cx, line_y - 7), (cx + 12, line_y), (cx, line_y + 7), (cx - 12, line_y)], fill=225)

    # Subtle italic serif subtitle
    f_sub = ImageFont.truetype(str(FONT_BELL_I), sub_pt)
    sub_txt = "A b y s s a l   E x t r a c t i o n"
    sbb = md.textbbox((0, 0), sub_txt, font=f_sub)
    sw = sbb[2] - sbb[0]
    md.text(((w - sw) // 2 - sbb[0], line_y + int(h * 0.045) - sbb[1]), sub_txt, fill=215, font=f_sub)

    if include_cn and FONT_CN.exists():
        f_cn = ImageFont.truetype(str(FONT_CN), cn_pt)
        cn_txt = "灵 纹 产 线 · 深 渊 撤 离"
        cbb = md.textbbox((0, 0), cn_txt, font=f_cn)
        cw = cbb[2] - cbb[0]
        md.text(((w - cw) // 2 - cbb[0], line_y + int(h * 0.16) - cbb[1]), cn_txt, fill=235, font=f_cn)

    # Soft icy blue outer luminous halo (subtle & poetic on pure snow-white!)
    halo_mask = mask.filter(ImageFilter.GaussianBlur(radius=9.0))
    halo = Image.new("RGBA", (w, h), (96, 152, 255, 255))
    halo.putalpha(ImageChops.multiply(halo_mask, Image.new("L", (w, h), 82)))

    # Main gradient blue calligraphy fill
    grad = make_blue_gradient(w, h)
    grad.putalpha(mask)

    # Subtle crisp specular sheen inside upper portion of strokes
    sheen_mask = ImageChops.offset(mask, 0, 3)
    sheen_edge = ImageChops.subtract(mask, sheen_mask)
    sheen = Image.new("RGBA", (w, h), (225, 244, 255, 255))
    sheen.putalpha(ImageChops.multiply(sheen_edge, Image.new("L", (w, h), 140)))

    comp = Image.alpha_composite(halo, grad)
    comp = Image.alpha_composite(comp, sheen)
    comp = draw_glitter_specks(comp, mask, seed=20261214, count=95 if w > 1000 else 36)

    comp.save(out_path, format="PNG", optimize=True)
    print(f"Saved {out_path.name} ({out_path.stat().st_size / 1024:.1f} KB)")


def main() -> None:
    ART_DIR.mkdir(parents=True, exist_ok=True)
    render_calligraphy_logo(ART_DIR / "title_runeline_italic.png", (1600, 480), main_pt=225, sub_pt=38, cn_pt=26, include_cn=False)
    render_calligraphy_logo(ART_DIR / "home_title_emblem.png", (760, 260), main_pt=108, sub_pt=20, cn_pt=22, include_cn=True)


if __name__ == "__main__":
    main()
