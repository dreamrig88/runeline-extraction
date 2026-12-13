#!/usr/bin/env python3
"""
生成 10 种「点·线·面」高对比度机械墨影敌人模型（256x256 矢量 SVG，全部朝右冲向防御城门）。
配色克制统一：深墨黑主体 + 冷银钢甲切面 + 极细纯白轮廓高光 + 极少量战术绯红核心点/眼缝。
"""
from __future__ import annotations
from pathlib import Path

OUT_DIR = Path(__file__).resolve().parent.parent / "assets" / "enemies"

HEADER = """<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256">
  <defs>
    <linearGradient id="steel" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#f5f4ef"/>
      <stop offset="55%" stop-color="#9ca3b0"/>
      <stop offset="100%" stop-color="#2b303b"/>
    </linearGradient>
    <linearGradient id="ink" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#262a35"/>
      <stop offset="55%" stop-color="#101218"/>
      <stop offset="100%" stop-color="#06070a"/>
    </linearGradient>
    <linearGradient id="blade" x1="0" y1="0" x2="1" y2="0">
      <stop offset="0%" stop-color="#1430ff"/>
      <stop offset="55%" stop-color="#d8dfee"/>
      <stop offset="100%" stop-color="#ffffff"/>
    </linearGradient>
    <filter id="flare" x="-30%" y="-30%" width="160%" height="160%">
      <feGaussianBlur stdDeviation="2.5" result="b"/>
      <feMerge><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge>
    </filter>
  </defs>
"""

def star_flare(cx: float, cy: float, rx: float, ry: float, col: str = "#ffffff") -> str:
    return (
        f'<g filter="url(#flare)">'
        f'<polygon points="{cx},{cy-ry} {cx+2.2},{cy-2.2} {cx+rx},{cy} {cx+2.2},{cy+2.2} '
        f'{cx},{cy+ry} {cx-2.2},{cy+2.2} {cx-rx},{cy} {cx-2.2},{cy-2.2}" fill="{col}"/>'
        f'<circle cx="{cx}" cy="{cy}" r="3.2" fill="#ffffff"/>'
        f'</g>'
    )

ENEMIES: dict[int, str] = {
    # 400001 裂隙爬行者 — 刀锋机械螳螂/蛛形掠食者
    400001: """
    <g stroke="#0d0f14" stroke-linejoin="miter">
      <!-- 后足与刀锋步足 -->
      <path d="M98,144 L54,122 L28,186 L42,188 L64,138 L94,154 Z" fill="url(#ink)" stroke-width="1.8"/>
      <path d="M126,148 L96,174 L84,218 L96,216 L110,180 L134,158 Z" fill="url(#ink)" stroke-width="1.8"/>
      <!-- 镰刀前肢 -->
      <path d="M160,136 L208,108 L236,158 L220,162 L198,126 L168,148 Z" fill="url(#blade)" stroke-width="2"/>
      <!-- 节肢甲壳躯干 -->
      <polygon points="44,118 96,104 152,114 188,134 158,154 96,154 58,136" fill="url(#ink)" stroke-width="2.2"/>
      <polygon points="96,104 152,114 134,132 82,126" fill="url(#steel)" stroke-width="1.5"/>
      <!-- 锐利头甲与绯红单眼 -->
      <polygon points="154,112 206,122 222,138 180,144 156,132" fill="url(#ink)" stroke-width="2"/>
      <line x1="60" y1="126" x2="184" y2="128" stroke="#ffffff" stroke-width="1.2" opacity="0.65"/>
      <circle cx="192" cy="130" r="4.5" fill="#e03e4d" stroke="#ffffff" stroke-width="1.2"/>
      <!-- 浮尘点 -->
      <circle cx="46" cy="96" r="2" fill="#dce4f0" opacity="0.7"/>
      <circle cx="30" cy="112" r="1.4" fill="#dce4f0" opacity="0.5"/>
    </g>
    """ + star_flare(192, 130, 14, 14, "#ff5566"),

    # 400002 蚀骨奔袭者 — 极速流线刃翼猎犬
    400002: """
    <g stroke="#0d0f14" stroke-linejoin="miter">
      <!-- 速度残影线 -->
      <line x1="14" y1="112" x2="96" y2="112" stroke="#dce4f0" stroke-width="1.5" opacity="0.55"/>
      <line x1="22" y1="138" x2="84" y2="138" stroke="#dce4f0" stroke-width="1.2" opacity="0.35"/>
      <!-- 后跃双足 -->
      <path d="M90,140 L48,176 L32,208 L48,204 L70,174 L106,148 Z" fill="url(#ink)" stroke-width="1.8"/>
      <path d="M168,136 L204,174 L224,206 L208,206 L188,172 L154,146 Z" fill="url(#ink)" stroke-width="1.8"/>
      <!-- 后掠银翼脊刺 -->
      <polygon points="122,114 48,74 74,108 30,96 94,126" fill="url(#blade)" stroke-width="1.8"/>
      <!-- 流线躯体与尖喙头骨 -->
      <polygon points="62,130 144,108 198,118 238,128 196,144 128,148 76,144" fill="url(#ink)" stroke-width="2.2"/>
      <polygon points="144,108 198,118 176,130 124,126" fill="url(#steel)" stroke-width="1.4"/>
      <line x1="186" y1="124" x2="220" y2="127" stroke="#e03e4d" stroke-width="3.2"/>
    </g>
    """ + star_flare(206, 125, 16, 10, "#ff4d5e"),

    # 400003 玄铁盾卫 — 粗野主义重型塔盾步兵
    400003: """
    <g stroke="#0d0f14" stroke-linejoin="miter">
      <!-- 机体与重足 -->
      <polygon points="78,162 66,224 94,224 106,168" fill="url(#ink)" stroke-width="2"/>
      <polygon points="122,162 134,224 162,224 148,162" fill="url(#ink)" stroke-width="2"/>
      <polygon points="64,74 144,68 164,164 74,166" fill="url(#ink)" stroke-width="2.2"/>
      <!-- 头盔 -->
      <polygon points="94,40 138,44 146,72 88,72" fill="url(#steel)" stroke-width="2"/>
      <line x1="112" y1="56" x2="142" y2="58" stroke="#e03e4d" stroke-width="3.2"/>
      <!-- 巨型倾斜玄铁塔盾 -->
      <polygon points="154,34 218,52 204,222 146,214" fill="url(#steel)" stroke-width="2.6"/>
      <polygon points="164,48 206,60 194,208 158,202" fill="url(#ink)" stroke-width="1.4"/>
      <line x1="184" y1="52" x2="174" y2="210" stroke="#ffffff" stroke-width="2" opacity="0.8"/>
      <line x1="158" y1="114" x2="206" y2="120" stroke="#ffffff" stroke-width="1.6"/>
      <rect x="174" y="102" width="12" height="28" fill="#e03e4d" stroke="none"/>
    </g>
    """,

    # 400004 炼狱铁骑 — 重装冲锋长枪骑兵
    400004: """
    <g stroke="#0d0f14" stroke-linejoin="miter">
      <!-- 战马机甲四足 -->
      <polygon points="62,152 38,220 56,220 82,160" fill="url(#ink)" stroke-width="1.8"/>
      <polygon points="148,154 176,220 196,220 166,154" fill="url(#ink)" stroke-width="1.8"/>
      <!-- 装甲躯干 -->
      <polygon points="48,118 118,108 182,118 194,148 156,162 66,160" fill="url(#ink)" stroke-width="2.2"/>
      <polygon points="118,108 182,118 166,138 106,132" fill="url(#steel)" stroke-width="1.5"/>
      <!-- 骑手肩甲与尖盔 -->
      <polygon points="90,52 132,46 150,112 86,114" fill="url(#ink)" stroke-width="2"/>
      <polygon points="104,28 136,36 126,54 98,50" fill="url(#steel)" stroke-width="1.8"/>
      <!-- 超长突击白刃骑枪 -->
      <polygon points="88,88 250,96 250,101 88,104" fill="url(#blade)" stroke-width="1.8"/>
      <polygon points="140,80 156,96 140,112 132,96" fill="url(#steel)" stroke-width="1.6"/>
      <circle cx="122" cy="42" r="3" fill="#e03e4d"/>
    </g>
    """ + star_flare(246, 98, 22, 12, "#ffffff"),

    # 400005 蚀刻重甲傀儡 — 巨石建筑级重装攻城傀儡
    400005: """
    <g stroke="#0d0f14" stroke-linejoin="miter">
      <!-- 粗壮液压双腿 -->
      <polygon points="64,162 52,232 96,232 104,166" fill="url(#ink)" stroke-width="2.2"/>
      <polygon points="138,162 152,232 198,232 182,162" fill="url(#ink)" stroke-width="2.2"/>
      <!-- 宽大肩部巨石装甲 -->
      <polygon points="34,58 102,42 156,42 222,64 202,168 54,168" fill="url(#ink)" stroke-width="2.6"/>
      <polygon points="44,64 102,48 112,114 48,118" fill="url(#steel)" stroke-width="1.8"/>
      <polygon points="154,48 214,68 202,118 144,114" fill="url(#steel)" stroke-width="1.8"/>
      <!-- 胸口竖直能量缝 -->
      <polygon points="118,62 138,62 134,146 122,146" fill="#06070a" stroke="#ffffff" stroke-width="1.8"/>
      <line x1="128" y1="70" x2="128" y2="138" stroke="#e03e4d" stroke-width="4"/>
      <!-- 蚀刻几何纹线 -->
      <polyline points="62,134 108,134 114,152" fill="none" stroke="#ffffff" stroke-width="1.5" opacity="0.7"/>
      <polyline points="194,134 148,134 142,152" fill="none" stroke="#ffffff" stroke-width="1.5" opacity="0.7"/>
    </g>
    """ + star_flare(128, 98, 18, 22, "#ff4d5e"),

    # 400006 暗渊裂空魔 — 浮空几何光环炽天使
    400006: """
    <g stroke="#0d0f14" stroke-linejoin="miter">
      <!-- 双重倾斜轨道巨环 -->
      <ellipse cx="128" cy="124" rx="92" ry="30" transform="rotate(-24 128 124)" fill="none" stroke="#dce4f0" stroke-width="2.6"/>
      <ellipse cx="128" cy="124" rx="74" ry="22" transform="rotate(28 128 124)" fill="none" stroke="#8d99ad" stroke-width="1.6"/>
      <!-- 六翼锐利刀片光羽 -->
      <polygon points="122,102 36,42 96,116" fill="url(#blade)" stroke-width="1.5"/>
      <polygon points="122,138 30,190 100,146" fill="url(#steel)" stroke-width="1.5"/>
      <polygon points="146,102 228,54 166,118" fill="url(#blade)" stroke-width="1.5"/>
      <!-- 菱形黑曜核心体 -->
      <polygon points="128,44 168,124 128,214 90,124" fill="url(#ink)" stroke-width="2.4"/>
      <polygon points="128,74 150,124 128,174 106,124" fill="url(#steel)" stroke-width="1.4"/>
      <circle cx="134" cy="124" r="10" fill="#07080b" stroke="#ffffff" stroke-width="2"/>
    </g>
    """ + star_flare(134, 124, 28, 28, "#ffffff"),

    # 400007 熔炉重盾统领 — 精英双盾重装统领
    400007: """
    <g stroke="#0d0f14" stroke-linejoin="miter">
      <!-- 王冠尖角 -->
      <polygon points="88,18 110,54 128,22 146,54 168,18 154,68 102,68" fill="url(#blade)" stroke-width="2"/>
      <!-- 巨型双层合盾主体 -->
      <polygon points="36,74 114,56 120,224 48,208" fill="url(#ink)" stroke-width="2.4"/>
      <polygon points="134,56 226,74 214,226 132,226" fill="url(#steel)" stroke-width="2.6"/>
      <polygon points="146,72 212,86 202,212 146,212" fill="url(#ink)" stroke-width="1.6"/>
      <!-- 中央熔核裂缝 -->
      <polygon points="112,68 140,68 136,210 116,210" fill="#160a0d" stroke="#e03e4d" stroke-width="2"/>
      <line x1="126" y1="76" x2="126" y2="202" stroke="#ff4f60" stroke-width="5"/>
      <line x1="56" y1="128" x2="206" y2="128" stroke="#ffffff" stroke-width="2" opacity="0.8"/>
    </g>
    """ + star_flare(126, 128, 26, 26, "#ff5263"),

    # 400008 噬灵疾影 — 墨刃双刀幽影刺客
    400008: """
    <g stroke="#0d0f14" stroke-linejoin="miter">
      <!-- 破散墨迹披风 -->
      <polygon points="24,96 108,74 148,124 88,186 22,196 64,148 34,132" fill="url(#ink)" stroke-width="1.8"/>
      <!-- 疾影躯体 -->
      <polygon points="104,54 152,66 164,158 102,162" fill="url(#ink)" stroke-width="2"/>
      <polygon points="124,32 162,46 146,66 116,58" fill="url(#steel)" stroke-width="1.8"/>
      <!-- 双曲银月长刀 -->
      <path d="M138,94 Q204,56 244,44 Q212,84 152,110 Z" fill="url(#blade)" stroke-width="2"/>
      <path d="M144,138 Q210,136 246,162 Q200,164 142,152 Z" fill="url(#blade)" stroke-width="2"/>
      <!-- 飘散墨尘点 -->
      <rect x="26" y="72" width="6" height="6" fill="#dce4f0" opacity="0.7"/>
      <rect x="44" y="198" width="5" height="5" fill="#e03e4d" opacity="0.85"/>
    </g>
    """ + star_flare(148, 48, 18, 12, "#ff4d5e"),

    # 400009 深渊守门巨像 — 宏伟教堂双角巨像
    400009: """
    <g stroke="#0d0f14" stroke-linejoin="miter">
      <!-- 悬浮背环 -->
      <circle cx="128" cy="88" r="76" fill="none" stroke="#dce4f0" stroke-width="2.4" stroke-dasharray="28 8 6 8"/>
      <!-- 巨像肩柱与双足 -->
      <polygon points="48,62 94,32 162,32 208,62 192,234 144,234 136,166 120,166 112,234 64,234" fill="url(#ink)" stroke-width="2.6"/>
      <polygon points="56,68 98,42 110,136 62,144" fill="url(#steel)" stroke-width="1.6"/>
      <polygon points="200,68 158,42 146,136 194,144" fill="url(#steel)" stroke-width="1.6"/>
      <!-- 巨角面甲与十字裂纹 -->
      <polygon points="104,14 128,46 152,14 144,68 112,68" fill="url(#blade)" stroke-width="2"/>
      <line x1="128" y1="68" x2="128" y2="162" stroke="#e03e4d" stroke-width="4.5"/>
      <line x1="88" y1="108" x2="168" y2="108" stroke="#ffffff" stroke-width="2.2"/>
    </g>
    """ + star_flare(128, 108, 30, 30, "#ffffff"),

    # 400010 龙渊镇世古龙 — 终极机械墨影深渊古龙 BOSS
    400010: """
    <g stroke="#0d0f14" stroke-linejoin="miter">
      <!-- 巨大骨翼剪影 -->
      <polygon points="94,104 16,24 62,84 12,68 78,124" fill="url(#blade)" stroke-width="2"/>
      <polygon points="114,96 54,18 116,66 138,108" fill="url(#steel)" stroke-width="1.8"/>
      <!-- 蜿蜒龙躯与节状钢鳞 -->
      <path d="M18,184 Q56,216 96,174 T168,128 L192,98 L152,92 Q112,126 76,154 T18,184 Z" fill="url(#ink)" stroke-width="2.6"/>
      <polygon points="78,154 114,132 138,142 98,172" fill="url(#steel)" stroke-width="1.4"/>
      <polygon points="116,126 152,102 174,114 136,138" fill="url(#steel)" stroke-width="1.4"/>
      <!-- 龙首、皇冠逆角与颌刃 -->
      <polygon points="154,68 214,60 248,86 218,106 164,102" fill="url(#ink)" stroke-width="2.6"/>
      <polygon points="164,68 124,28 184,56 156,18 202,60" fill="url(#blade)" stroke-width="2"/>
      <polygon points="178,104 236,114 214,128 168,116" fill="url(#steel)" stroke-width="1.8"/>
      <!-- 龙瞳烈焰绯红星芒 -->
      <polygon points="196,78 218,80 206,88" fill="#e03e4d" stroke="#ffffff" stroke-width="1.2"/>
      <!-- 环绕浮空碎片点 -->
      <polygon points="36,142 46,136 42,148" fill="#ffffff" opacity="0.8"/>
      <polygon points="222,42 234,38 228,50" fill="#e03e4d" opacity="0.9"/>
    </g>
    """ + star_flare(206, 82, 34, 28, "#ff4757"),
}


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    for eid, body in ENEMIES.items():
        svg = HEADER + body + "\n</svg>\n"
        p = OUT_DIR / f"enemy_{eid}.svg"
        p.write_text(svg, encoding="utf-8")
    print(f"Generated {len(ENEMIES)} Point-Line-Plane enemy models in {OUT_DIR}")


if __name__ == "__main__":
    main()
