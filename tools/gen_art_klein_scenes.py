#!/usr/bin/env python3
"""
生成 4 张 1280x720「克莱因蓝 × 档案纸白 × 粗野混凝土拱门 × 版画网点拼贴」场景图（深度致敬用户 6 张大师参考图）：
- bg_corridor.png    : W1-W3 混凝土巨拱长廊（半圆拱门 + 墨黑对角负空间 + 克莱因蓝月相弧 + 同心细刻圆 + 粗网点渐变）
- bg_furnace.png     : W4-W7 克莱因蓝星象版画碎构（大块克莱因蓝斜向网点云 + 拼贴蓝矩形 + 轨道细线 + 蚀日白轮）
- bg_vault.png       : W8-W10+ 巨月网点圣库（顶部巨型版画网点环形山巨月 + 两侧对称网点列 + 悬垂月相链 + 档案冷金印块）
- cover_monolith.png : 主界面 16:9 深蓝互动风拼贴画报（克莱因蓝拼贴色块 + 版画网点墨绘代理人 + 混凝土拱门 + 月相弧）
"""
from __future__ import annotations

import math
import random
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter, ImageOps

ART_DIR = Path(__file__).resolve().parent.parent / "assets" / "art"

PAPER = (238, 237, 232)
STONE = (212, 212, 206)
INK = (13, 15, 20)
KLEIN = (20, 48, 255)
KLEIN_SOFT = (46, 78, 245)
OCHRE = (176, 156, 74)


def make_concrete_paper(w: int, h: int, seed: int) -> Image.Image:
    rng = random.Random(seed)
    base = Image.new("RGB", (w, h), PAPER)
    noise1 = Image.effect_noise((w // 2, h // 2), 24.0).resize((w, h), Image.Resampling.BICUBIC).convert("RGB")
    noise2 = Image.effect_noise((w, h), 14.0).convert("RGB")
    base = Image.blend(base, noise1, 0.08)
    base = Image.blend(base, noise2, 0.045)
    # Subtle warm archival tone shift
    d = ImageDraw.Draw(base, "RGBA")
    for _ in range(18):
        x0 = rng.randint(0, w)
        y0 = rng.randint(0, h)
        r = rng.randint(60, 220)
        d.ellipse((x0 - r, y0 - r, x0 + r, y0 + r), fill=(195, 194, 188, 12))
    return base.convert("RGBA")


def draw_halftone_band(w: int, h: int, x0: int, y0: int, x1: int, y1: int, pitch: int, color: tuple[int, int, int], density_fn) -> Image.Image:
    """Authentic Ben-Day Risograph halftone dot matrix layer."""
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    row_i = 0
    for y in range(y0, y1, pitch):
        offset = (pitch // 2) if (row_i % 2 == 1) else 0
        row_i += 1
        for x in range(x0 + offset, x1, pitch):
            dens = density_fn(x, y)
            if dens <= 0.06:
                continue
            r = (pitch * 0.48) * min(1.0, dens)
            d.ellipse((x - r, y - r, x + r, y + r), fill=(color[0], color[1], color[2], int(235 * min(1.0, dens + 0.15))))
    return layer


def draw_concentric_engraving(layer: Image.Image, cx: float, cy: float, r_min: float, r_max: float, step: float, col: tuple[int, int, int, int]) -> None:
    d = ImageDraw.Draw(layer)
    r = r_min
    while r <= r_max:
        d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=col, width=1)
        r += step


def draw_lunar_phase_arc(layer: Image.Image, cx: float, cy: float, rx: float, ry: float, count: int, a0_deg: float, a1_deg: float, col: tuple[int, int, int], r_moon: float = 13.0) -> None:
    """True transparent-cut Klein-Blue crescent/gibbous lunar phases (no opaque white mask circles!)."""
    for i in range(count):
        t = i / float(max(1, count - 1))
        ang = math.radians(a0_deg + (a1_deg - a0_deg) * t)
        mx = cx + math.cos(ang) * rx
        my = cy + math.sin(ang) * ry
        sz = int(round(r_moon * (0.58 + 0.72 * math.sin(t * math.pi * 0.85 + 0.15))))
        box = sz * 2 + 6
        alpha = Image.new("L", (box, box), 0)
        ad = ImageDraw.Draw(alpha)
        c = box // 2
        ad.ellipse((c - sz, c - sz, c + sz, c + sz), fill=245)
        if t < 0.78:
            # Cut true crescent bite out of alpha channel
            bite = int(sz * (0.35 + 0.85 * (1.0 - t)))
            ad.ellipse((c - sz - bite, c - sz + int(sz * 0.18), c + sz - bite, c + sz + int(sz * 0.18)), fill=0)
        moon = Image.new("RGBA", (box, box), (*col, 255))
        moon.putalpha(alpha)
        layer.alpha_composite(moon, dest=(int(mx - c), int(my - c)))


def apply_risograph_paper_texture(img: Image.Image, strength: float = 0.09) -> Image.Image:
    """Weathers crisp shapes with authentic concrete plaster & Risograph ink grain."""
    w, h = img.size
    n1 = Image.effect_noise((w // 2, h // 2), 38.0).resize((w, h), Image.Resampling.BICUBIC).convert("L")
    n2 = Image.effect_noise((w, h), 22.0).convert("L")
    tex = ImageChops.multiply(n1, n2)
    tex = ImageEnhance.Contrast(tex).enhance(1.35).convert("RGB")
    return Image.blend(img.convert("RGB"), ImageChops.multiply(img.convert("RGB"), tex), strength)


def draw_slash_matrix(d: ImageDraw.ImageDraw, x0: int, y0: int, cols: int, rows: int, step_x: int, step_y: int, col: tuple[int, int, int, int]) -> None:
    for r in range(rows):
        for c in range(cols):
            px = x0 + c * step_x
            py = y0 + r * step_y
            d.line([(px - 3, py + 5), (px + 3, py - 5)], fill=col, width=1)


def draw_branch_silhouette(d: ImageDraw.ImageDraw, rng: random.Random, x: float, y_base: float, height: float, col: tuple[int, int, int, int]) -> None:
    """Delicate architectural dry-branch ink silhouette (Reference Image 1 motif)."""
    cx, cy = x, y_base
    segs = 7
    for s in range(segs):
        ny = cy - height / segs
        nx = cx + rng.uniform(-7, 7)
        w = max(1, int(4.2 * (1.0 - s / float(segs))))
        d.line([(cx, cy), (nx, ny)], fill=col, width=w)
        if s >= 2 and rng.random() < 0.65:
            bx = nx + rng.choice([-1, 1]) * rng.uniform(14, 34)
            by = ny - rng.uniform(12, 32)
            d.line([(nx, ny), (bx, by)], fill=col, width=max(1, w - 1))
        cx, cy = nx, ny


def draw_causeway_deck(layer: Image.Image, y_deck: int, col_top: tuple[int, int, int], col_line: tuple[int, int, int]) -> None:
    """Clean light concrete bridge floor so dark carbon-ink enemy models pop with 100% clarity."""
    w, h = layer.size
    d = ImageDraw.Draw(layer)
    d.rectangle((0, y_deck, w, h), fill=(*col_top, 245))
    # Crisp 2px carbon-ink top curb + recessed concrete shadow band
    d.line([(0, y_deck), (w, y_deck)], fill=(*INK, 255), width=2)
    d.rectangle((0, y_deck + 2, w, y_deck + 10), fill=(176, 178, 174, 210))
    d.line([(0, y_deck + 10), (w, y_deck + 10)], fill=(*INK, 145), width=1)
    # Perspective architectural slab expansion joints
    for x in range(40, w, 110):
        d.line([(x, y_deck + 10), (x - 52, h)], fill=(*col_line, 110), width=1)
    for frac in (0.30, 0.62):
        yy = int(y_deck + 10 + (h - y_deck - 10) * frac)
        d.line([(0, yy), (w, yy)], fill=(*col_line, 75), width=1)
    # Crisp Klein-Blue runway registration ticks along curb
    for x in range(60, w - 140, 120):
        d.rectangle((x, y_deck + 4, x + 16, y_deck + 7), fill=(*KLEIN, 225))


def build_corridor() -> None:
    """W1-W3: Concrete Brutalist Semicircular Arches + Diagonal Ink Cut + Klein-Blue Lunar Phase Arc (Ref Image 1 & 3)."""
    w, h = 1280, 720
    rng = random.Random(19991)
    base = make_concrete_paper(w, h, 101)
    art = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(art)

    # 1. Concentric fine-line engraving circles behind center arch (Ref Image 3)
    draw_concentric_engraving(art, 500, 340, 64, 340, 7.5, (28, 32, 40, 75))

    # 2. Monumental Brutalist Concrete Arch Tunnels receding into carbon-ink darkness (Ref Image 1)
    # Outer massive concrete arch wall
    d.pieslice((50, 115, 960, 990), 180, 360, fill=(214, 213, 207, 238), outline=(*INK, 230), width=2)
    # Recessed dark ink archway interior
    d.pieslice((140, 200, 870, 940), 180, 360, fill=(20, 22, 27, 245))
    # Secondary nested light-concrete inner arch (depth layering!)
    d.pieslice((185, 250, 680, 790), 180, 360, fill=(204, 203, 198, 235), outline=(*INK, 210), width=2)
    d.pieslice((255, 315, 610, 720), 180, 360, fill=(14, 16, 20, 245))

    # 3. Bold Black Architectural Negative-Space Diagonal Wedges at Top Corners (Ref Image 1)
    d.polygon([(0, 0), (w, 0), (w, 120), (880, 250), (620, 165), (340, 175), (170, 270), (0, 95)], fill=(12, 13, 17, 246))
    # Diagonal light beam shaft slicing down from upper-left to bottom-center
    d.polygon([(115, 0), (225, 0), (470, 520), (350, 520)], fill=(244, 243, 238, 120))
    d.line([(115, 0), (350, 520)], fill=(*INK, 190), width=2)

    # 4. Vertical brutalist datum pillar + Klein-Blue vertical collage strip (Ref Image 1)
    d.rectangle((378, 0, 412, 468), fill=(242, 241, 236, 250), outline=(*INK, 235), width=2)
    d.rectangle((396, 62, 426, 290), fill=(*KLEIN, 228))
    d.rectangle((276, 52, 418, 60), fill=(242, 241, 236, 250), outline=(*INK, 220), width=1)

    # 5. Sweeping Klein-Blue Lunar Phase Arc curving down the concrete arch! (Signature Ref Image 1!)
    draw_lunar_phase_arc(art, 420, 430, 215, 225, 13, -72, 74, KLEIN, r_moon=15.0)

    # 6. Halftone Risograph dot band along upper-right arch concrete surface
    ht = draw_halftone_band(w, h, 620, 140, 1080, 450, 9, INK, lambda x, y: max(0.0, 0.72 - math.hypot((x - 840) / 210.0, (y - 310) / 145.0)))
    art = Image.alpha_composite(art, ht)
    d = ImageDraw.Draw(art)

    # 7. Micro editorial slash matrices & ink dry-branch silhouettes
    draw_slash_matrix(d, 690, 255, 6, 4, 24, 18, (*INK, 150))
    draw_branch_silhouette(d, rng, 108, 468, 175, (*INK, 230))
    draw_branch_silhouette(d, rng, 152, 468, 118, (*KLEIN, 220))
    draw_branch_silhouette(d, rng, 770, 468, 195, (*INK, 220))
    draw_branch_silhouette(d, rng, 818, 468, 140, (*KLEIN, 215))

    # 8. Crisp Concrete Causeway Deck at bottom (y=462)
    draw_causeway_deck(art, 462, (226, 225, 219), (98, 102, 110))

    out = apply_risograph_paper_texture(Image.alpha_composite(base, art), 0.14)
    p = ART_DIR / "bg_corridor.png"
    out.save(p, format="PNG", optimize=True)
    print(f"Saved {p.name} ({p.stat().st_size / 1024:.1f} KB)")


def build_furnace() -> None:
    """W4-W7: Klein-Blue Halftone Wave + Collage Blue Swatch + Orbital Geometry + White Eclipse (Ref Image 4 & 5)."""
    w, h = 1280, 720
    rng = random.Random(19992)
    base = make_concrete_paper(w, h, 202)
    art = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(art)

    # 1. Sweeping diagonal Klein-Blue halftone dot-cloud wave (Ref Image 5!)
    ht_blue = draw_halftone_band(
        w, h, 0, 0, 1120, 470, 8, KLEIN,
        lambda x, y: max(0.0, 0.92 - abs((y - (360 - x * 0.28)) / 145.0)) * (0.65 + 0.35 * math.sin(x * 0.015))
    )
    art = Image.alpha_composite(art, ht_blue)

    # 2. Bold Electric Klein Blue Rectangular Collage Swatch (Signature Ref Image 4!)
    d = ImageDraw.Draw(art)
    d.rectangle((210, 196, 845, 368), fill=(*KLEIN, 232))
    # Archival ochre square collage stamp overlapping bottom-right corner (Ref Image 4 detail!)
    d.rectangle((776, 326, 868, 412), fill=(*OCHRE, 215))
    # Stark black graphic counter-rectangle on upper-left
    d.rectangle((148, 108, 226, 174), fill=(*INK, 245))

    # 3. Stark White Eclipse Sun with dark ink corona ring (Ref Image 5!)
    d.ellipse((282, 44, 418, 180), fill=(*INK, 235))
    d.ellipse((292, 54, 408, 170), fill=(248, 248, 245, 255))

    # 4. Crisp Diagonal Shards, Orbital Ellipses & Technical Wireframes (Ref Image 4 & 5)
    d.polygon([(576, 128), (642, 438), (748, 396)], fill=(116, 122, 134, 210), outline=(*INK, 240))
    d.polygon([(576, 128), (618, 290), (682, 272)], fill=(*KLEIN, 220))
    d.arc((-80, 130, 840, 520), 210, 355, fill=(*INK, 200), width=2)
    d.ellipse((340, 235, 760, 345), outline=(248, 248, 245, 220), width=2)
    d.line([(120, 0), (120, 462)], fill=(*INK, 210), width=1)
    d.line([(872, 0), (872, 462)], fill=(*INK, 210), width=1)
    # Klein-Blue pinpoint reticle nodes
    for (nx, ny, nr) in [(760, 152, 16), (824, 152, 6), (512, 398, 20), (558, 414, 12)]:
        d.ellipse((nx - nr, ny - nr, nx + nr, ny + nr), fill=(245, 244, 240, 240), outline=(*KLEIN, 245), width=3)

    # 5. Scattered crisp halftone ink splatters & slash ticks
    ht_ink = draw_halftone_band(w, h, 0, 260, 480, 462, 10, INK, lambda x, y: max(0.0, 0.72 - math.hypot((x - 160) / 240.0, (y - 380) / 140.0)))
    art = Image.alpha_composite(art, ht_ink)
    d = ImageDraw.Draw(art)
    draw_slash_matrix(d, 895, 110, 5, 6, 18, 18, (*INK, 155))

    # 6. Clean Concrete Causeway Deck at bottom
    draw_causeway_deck(art, 462, (224, 223, 217), (90, 94, 104))

    out = apply_risograph_paper_texture(Image.alpha_composite(base, art), 0.11)
    p = ART_DIR / "bg_furnace.png"
    out.save(p, format="PNG", optimize=True)
    print(f"Saved {p.name} ({p.stat().st_size / 1024:.1f} KB)")


def build_vault() -> None:
    """W8-W10+: Colossal Overhanging Halftone Moon + Symmetrical Dot Columns + Lunar Necklace (Ref Image 6!)."""
    w, h = 1280, 720
    base = make_concrete_paper(w, h, 303)
    art = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(art)

    # 1. Dark Engraving Void Band behind the overhanging moon (Ref Image 6!)
    d.rectangle((92, 86, 1060, 462), fill=(15, 17, 22, 245))
    # Symmetrical side archival paper columns with crisp ordered halftone dots (Signature Ref Image 6!)
    d.rectangle((0, 0, 92, 462), fill=(*PAPER, 255))
    d.rectangle((1060, 0, w, 462), fill=(*PAPER, 255))
    ht_left = draw_halftone_band(w, h, 6, 6, 90, 460, 11, INK, lambda x, y: 0.25 + 0.55 * (x / 90.0))
    ht_right = draw_halftone_band(w, h, 1064, 6, w - 6, 460, 11, INK, lambda x, y: 0.25 + 0.55 * ((w - x) / 220.0))
    art = Image.alpha_composite(art, ht_left)
    art = Image.alpha_composite(art, ht_right)

    # 2. Radiating fine white engraving burst lines behind center!
    d = ImageDraw.Draw(art)
    cx, cy = 560, 290
    for k in range(72):
        ang = (k / 72.0) * math.tau
        r0 = 90 + (k % 3) * 18
        r1 = 270 + (k % 5) * 28
        d.line([(cx + math.cos(ang) * r0, cy + math.sin(ang) * r0),
                (cx + math.cos(ang) * r1, cy + math.sin(ang) * r1)], fill=(238, 237, 232, 130), width=1)

    # 3. Colossal Halftone-Screened Moon Overhanging from Top Edge (Signature Ref Image 6!)
    moon_cx, moon_cy, moon_r = 560, -210, 435
    d.ellipse((moon_cx - moon_r, moon_cy - moon_r, moon_cx + moon_r, moon_cy + moon_r), fill=(234, 233, 226, 255), outline=(*INK, 255), width=3)
    ht_moon = draw_halftone_band(
        w, h, 110, 0, 1010, 240, 8, INK,
        lambda x, y: (0.62 if math.hypot(x - moon_cx, y - moon_cy) < moon_r - 4 else 0.0) * (0.28 + 0.65 * abs(math.sin(x * 0.018 + y * 0.022)))
    )
    art = Image.alpha_composite(art, ht_moon)

    # 4. Klein-Blue & Ink Lunar Phase Necklace floating beneath the giant moon!
    draw_lunar_phase_arc(art, 560, 210, 195, 78, 11, 12, 168, KLEIN, r_moon=14.5)
    d = ImageDraw.Draw(art)
    # Concentric thin Klein-Blue halo ring + ochre archival seal stamp
    d.ellipse((cx - 120, cy - 120, cx + 120, cy + 120), outline=(*KLEIN, 225), width=2)
    d.rectangle((965, 368, 1032, 436), fill=(*OCHRE, 235), outline=(*PAPER, 220), width=2)

    # 5. Clean Light Concrete Causeway Deck at bottom
    draw_causeway_deck(art, 462, (226, 224, 214), (88, 90, 96))

    out = apply_risograph_paper_texture(Image.alpha_composite(base, art), 0.10)
    p = ART_DIR / "bg_vault.png"
    out.save(p, format="PNG", optimize=True)
    print(f"Saved {p.name} ({p.stat().st_size / 1024:.1f} KB)")


def build_hub_cover() -> None:
    """16:9 Bluepoch Exhibition Poster: Concrete Arch + Bold Klein Blue Swatch + Risograph Artificer Engraving."""
    w, h = 1280, 720
    rng = random.Random(19990)
    base = make_concrete_paper(w, h, 909)
    art = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(art)

    # 1. Concentric engraving circles on left focal axis (Ref Image 3)
    draw_concentric_engraving(art, 360, 320, 48, 330, 7.0, (24, 28, 36, 95))

    # 2. Concrete semi-circular arch & bold black negative space wedge (Ref Image 1)
    d.pieslice((-20, 75, 780, 910), 180, 360, fill=(214, 213, 207, 230), outline=(*INK, 235), width=2)
    d.polygon([(0, 0), (w, 0), (w, 90), (640, 145), (140, 195), (0, 110)], fill=(12, 13, 17, 245))

    # 3. Bold Electric Klein Blue Editorial Collage Swatch behind artificer! (Ref Image 4!)
    d.rectangle((72, 185, 650, 415), fill=(*KLEIN, 238))
    # Subtle archival ochre stamp overlapping corner
    d.rectangle((595, 365, 668, 438), fill=(*OCHRE, 230))
    # Halftone dot screen across upper-left sky
    ht = draw_halftone_band(w, h, 0, 120, 720, 560, 8, INK, lambda x, y: max(0.0, 0.55 - math.hypot((x - 160) / 260.0, (y - 340) / 240.0)))
    art = Image.alpha_composite(art, ht)

    # 4. Risograph High-Contrast Ink Portrait of our ComfyUI Artificer!
    src_path = ART_DIR / "cover_workshop.png"
    if src_path.exists():
        with Image.open(src_path) as raw:
            raw = raw.convert("RGB").crop((54, 0, 486, 810))
            gray = ImageOps.grayscale(raw)
            gray = ImageEnhance.Contrast(gray).enhance(1.55)
            gray = ImageEnhance.Brightness(gray).enhance(1.06)
            # Crisp archival ink & warm paper duotone (ZERO muddy purple/orange!)
            ink_im = ImageOps.colorize(gray, black="#0b0d12", mid="#6d7380", white="#f5f4ef").convert("RGBA")
            ink_im = ink_im.resize((356, 668), Image.Resampling.LANCZOS)
            mw, mh = ink_im.size
            # Clean hard-edged editorial photo-collage crop frame (Bluepoch zine feel!) + subtle fade at bottom
            mask = Image.new("L", (mw, mh), 248)
            md = ImageDraw.Draw(mask)
            for y in range(int(mh * 0.82), mh):
                t = max(0.0, (y - mh * 0.82) / (mh * 0.18))
                md.line([(0, y), (mw, y)], fill=int(248 * (1.0 - t)))
            ink_im.putalpha(mask)
            # Hard offset carbon-ink shadow behind photo strip!
            sd = ImageDraw.Draw(art)
            sd.rectangle((202, 52, 202 + mw, 52 + mh - 60), fill=(*INK, 235))
            art.alpha_composite(ink_im, dest=(194, 44))
            sd.rectangle((194, 44, 194 + mw, 44 + mh - 56), outline=(*INK, 255), width=2)

    # 5. Sweeping Klein-Blue Lunar Phase Arc + Editorial Registration Lines
    draw_lunar_phase_arc(art, 355, 360, 265, 225, 11, -55, 58, KLEIN, r_moon=13.5)
    d = ImageDraw.Draw(art)
    d.line([(68, 0), (68, h)], fill=(*INK, 195), width=1)
    draw_slash_matrix(d, 580, 125, 5, 3, 20, 16, (*PAPER, 190))

    out = apply_risograph_paper_texture(Image.alpha_composite(base, art), 0.08)
    p = ART_DIR / "cover_monolith.png"
    out.save(p, format="PNG", optimize=True)
    print(f"Saved {p.name} ({p.stat().st_size / 1024:.1f} KB)")


def main() -> None:
    ART_DIR.mkdir(parents=True, exist_ok=True)
    build_corridor()
    build_furnace()
    build_vault()
    build_hub_cover()


if __name__ == "__main__":
    main()
