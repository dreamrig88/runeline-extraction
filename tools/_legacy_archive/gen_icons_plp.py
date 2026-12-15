#!/usr/bin/env python3
"""
重绘全部 25 枚组件 / 奇物 / 保险锁为「点·线·面」高精度工业建筑蓝图模型（256x256 透明底 SVG）。
去除旧版紫金粗框卡通感，改为锐利结构线 + 银白切面 + 极少量冷金/绯红焦点，8x6 下依然清晰可辨。
"""
from __future__ import annotations
from pathlib import Path

OUT_DIR = Path(__file__).resolve().parent.parent / "assets" / "icons"

HEADER = """<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256">
  <defs>
    <linearGradient id="metal" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#f4f7fb"/>
      <stop offset="50%" stop-color="#9ca6b8"/>
      <stop offset="100%" stop-color="#303846"/>
    </linearGradient>
    <linearGradient id="dark" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#2c3340"/>
      <stop offset="100%" stop-color="#0d1016"/>
    </linearGradient>
    <linearGradient id="champagne" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#f5ecd8"/>
      <stop offset="55%" stop-color="#cbb88e"/>
      <stop offset="100%" stop-color="#6e5e3d"/>
    </linearGradient>
    <linearGradient id="ice" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#eef8ff"/>
      <stop offset="60%" stop-color="#8ec0e6"/>
      <stop offset="100%" stop-color="#2d4966"/>
    </linearGradient>
    <linearGradient id="crimson" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#ff8c96"/>
      <stop offset="55%" stop-color="#e03e4d"/>
      <stop offset="100%" stop-color="#5c131d"/>
    </linearGradient>
  </defs>
"""

def star(cx: float, cy: float, r: float, col: str = "#ffffff") -> str:
    return (
        f'<polygon points="{cx},{cy-r} {cx+r*0.16},{cy-r*0.16} {cx+r},{cy} {cx+r*0.16},{cy+r*0.16} '
        f'{cx},{cy+r} {cx-r*0.16},{cy+r*0.16} {cx-r},{cy} {cx-r*0.16},{cy-r*0.16}" fill="{col}"/>'
    )

def corner_ticks(col: str = "#8a95a8") -> str:
    return (
        f'<g stroke="{col}" stroke-width="2" fill="none" opacity="0.55">'
        '<polyline points="22,42 22,22 42,22"/><polyline points="214,22 234,22 234,42"/>'
        '<polyline points="22,214 22,234 42,234"/><polyline points="214,234 234,234 234,214"/>'
        '</g>'
    )

ICONS: dict[str, str] = {
    # ==================== TIER 0: SOURCES ====================
    # 200001 灵纹发生器 — 精密星核反应堆
    "mod_200001": corner_ticks() + """
    <g stroke="#eef3f9" stroke-width="3" fill="none">
      <circle cx="128" cy="128" r="78" stroke-dasharray="34 10 8 10" opacity="0.85"/>
      <polygon points="128,42 204,128 128,214 52,128" fill="url(#dark)" stroke-width="3.5"/>
      <polygon points="128,68 180,128 128,188 76,128" fill="url(#metal)" stroke-width="2"/>
      <line x1="128" y1="20" x2="128" y2="54"/><line x1="128" y1="202" x2="128" y2="236"/>
      <line x1="20" y1="128" x2="54" y2="128"/><line x1="202" y1="128" x2="236" y2="128"/>
    </g>
    """ + star(128, 128, 42, "#ffffff"),

    # 200002 星跃中继核 — 双环跃迁发射塔 (reach=2)
    "mod_200002": corner_ticks("#9dc4e0") + """
    <g stroke="#eef3f9" fill="none">
      <circle cx="128" cy="128" r="88" stroke="#9dc4e0" stroke-width="2.5" stroke-dasharray="16 12"/>
      <circle cx="128" cy="128" r="56" stroke="#ffffff" stroke-width="3"/>
      <polygon points="128,26 146,110 230,128 146,146 128,230 110,146 26,128 110,110" fill="url(#ice)" stroke="#ffffff" stroke-width="2.5"/>
      <circle cx="128" cy="128" r="18" fill="#080a0f" stroke="#ffffff" stroke-width="3"/>
    </g>
    """ + star(128, 128, 30, "#ffffff"),

    # 200003 血祭魔炉 — 黑曜裂隙献祭方尖核
    "mod_200003": corner_ticks("#e03e4d") + """
    <g stroke="#f0f4fa" fill="none">
      <polygon points="128,28 198,80 178,218 78,218 58,80" fill="url(#dark)" stroke-width="3.5"/>
      <polygon points="128,54 166,102 128,194 90,102" fill="url(#crimson)" stroke="#ffffff" stroke-width="2.5"/>
      <line x1="40" y1="128" x2="216" y2="128" stroke="#e03e4d" stroke-width="2.5" opacity="0.8"/>
      <line x1="128" y1="22" x2="128" y2="234" stroke="#ffffff" stroke-width="1.8" opacity="0.65"/>
    </g>
    """ + star(128, 114, 34, "#ffffff"),

    # ==================== TIER 1: CATALYSTS & REFINERS ====================
    # 200101 聚能催化器 — 聚焦棱镜增幅环
    "mod_200101": corner_ticks() + """
    <g stroke="#eef3f9" fill="none">
      <polygon points="128,36 212,188 44,188" fill="url(#dark)" stroke-width="3.5"/>
      <polygon points="128,74 176,166 80,166" fill="url(#metal)" stroke-width="2.5"/>
      <line x1="34" y1="112" x2="222" y2="112" stroke="#ffffff" stroke-width="2" opacity="0.7"/>
      <circle cx="128" cy="136" r="14" fill="#ffffff"/>
    </g>
    """ + star(128, 136, 30, "#ffffff"),

    # 200102 疾风加速仪 — 三叶精密涡轮转子
    "mod_200102": corner_ticks("#9dc4e0") + """
    <g stroke="#eef3f9" fill="none">
      <circle cx="128" cy="128" r="82" stroke="#8a95a8" stroke-width="2.5" stroke-dasharray="40 16"/>
      <path d="M128,128 L128,38 A90,90 0 0,1 196,86 Z" fill="url(#metal)" stroke-width="2.5"/>
      <path d="M128,128 L206,174 A90,90 0 0,1 124,218 Z" fill="url(#metal)" stroke-width="2.5"/>
      <path d="M128,128 L50,170 A90,90 0 0,1 60,82 Z" fill="url(#metal)" stroke-width="2.5"/>
      <circle cx="128" cy="128" r="24" fill="url(#dark)" stroke="#ffffff" stroke-width="3"/>
      <circle cx="128" cy="128" r="8" fill="#ffffff"/>
    </g>
    """,

    # 200103 炼金坩埚 — 冷金几何提纯精炼釜 (TIER_1_REFINER)
    "mod_200103": corner_ticks("#cbb88e") + """
    <g stroke="#ece0c2" fill="none">
      <polygon points="62,52 194,52 214,126 176,214 80,214 42,126" fill="url(#dark)" stroke-width="3.2"/>
      <polygon points="128,68 180,128 128,192 76,128" fill="url(#champagne)" stroke="#ffffff" stroke-width="2.4"/>
      <line x1="46" y1="128" x2="210" y2="128" stroke="#ece0c2" stroke-width="2" opacity="0.75"/>
      <circle cx="128" cy="128" r="20" fill="#0d1016" stroke="#ffffff" stroke-width="2.5"/>
    </g>
    """ + star(128, 128, 24, "#ffffff"),

    # 200104 破甲蚀刻仪 — 穿甲锥刺钻头矩阵
    "mod_200104": corner_ticks() + """
    <g stroke="#eef3f9" fill="none">
      <polygon points="50,62 128,36 206,62 206,154 128,224 50,154" fill="url(#dark)" stroke-width="3"/>
      <polygon points="128,28 164,132 128,210 92,132" fill="url(#metal)" stroke-width="3"/>
      <line x1="40" y1="132" x2="216" y2="132" stroke="#ffffff" stroke-width="2.5"/>
      <polyline points="78,90 128,128 178,90" stroke="#e03e4d" stroke-width="4"/>
    </g>
    """,

    # 200105 暴伤共鸣核 — 双重共振棱柱
    "mod_200105": corner_ticks("#e03e4d") + """
    <g stroke="#eef3f9" fill="none">
      <polygon points="128,26 218,128 128,230 38,128" fill="url(#dark)" stroke-width="3"/>
      <polygon points="128,54 188,128 128,202 68,128" fill="url(#crimson)" stroke-width="2.5"/>
      <polygon points="128,84 158,128 128,172 98,128" fill="#ffffff" stroke="none"/>
    </g>
    """ + star(128, 128, 36, "#ffffff"),

    # 200106 霜纹减速仪 — 六角冰晶几何阵列
    "mod_200106": corner_ticks("#9dc4e0") + """
    <g stroke="#d8eefc" fill="none">
      <polygon points="128,32 208,78 208,178 128,224 48,178 48,78" fill="url(#dark)" stroke-width="3"/>
      <polygon points="128,62 182,94 182,162 128,194 74,162 74,94" fill="url(#ice)" stroke="#ffffff" stroke-width="2"/>
      <line x1="128" y1="32" x2="128" y2="224" stroke-width="2.2"/>
      <line x1="48" y1="78" x2="208" y2="178" stroke-width="2.2"/>
      <line x1="208" y1="78" x2="48" y2="178" stroke-width="2.2"/>
      <circle cx="128" cy="128" r="14" fill="#ffffff"/>
    </g>
    """,

    # 200107 猩红熔炉 — 高风险双倍精炼釜
    "mod_200107": corner_ticks("#e03e4d") + """
    <g stroke="#f0f4fa" fill="none">
      <polygon points="56,52 200,52 216,120 176,214 80,214 40,120" fill="url(#dark)" stroke-width="3.5"/>
      <polygon points="74,84 182,84 162,188 94,188" fill="url(#crimson)" stroke-width="2.5"/>
      <line x1="36" y1="120" x2="220" y2="120" stroke="#ffffff" stroke-width="3"/>
      <polyline points="96,42 128,74 160,42" stroke="#cbb88e" stroke-width="3.5"/>
    </g>
    """ + star(128, 138, 32, "#ffffff"),

    # ==================== TIER 2: TURRETS (RECOGNIZABLE WEAPON MODELS) ====================
    # 200201 灵能弩 — 双轨精密磁轨弩
    "mod_200201": corner_ticks() + """
    <g stroke="#eef3f9" fill="none">
      <!-- 弓翼 -->
      <path d="M96,128 L66,44 L112,72 L128,108 L144,72 L190,44 L160,128" fill="url(#metal)" stroke-width="3"/>
      <line x1="66" y1="44" x2="128" y2="178" stroke="#9dc4e0" stroke-width="2"/>
      <line x1="190" y1="44" x2="128" y2="178" stroke="#9dc4e0" stroke-width="2"/>
      <!-- 弩身与发射导轨 -->
      <polygon points="116,32 140,32 144,218 112,218" fill="url(#dark)" stroke-width="3.2"/>
      <polygon points="128,18 142,56 128,74 114,56" fill="#ffffff" stroke="none"/>
      <line x1="128" y1="52" x2="128" y2="210" stroke="#ffffff" stroke-width="3"/>
    </g>
    """,

    # 200202 奥术尖塔 — 棱柱光束尖塔
    "mod_200202": corner_ticks("#9dc4e0") + """
    <g stroke="#eef3f9" fill="none">
      <polygon points="128,22 178,196 154,224 102,224 78,196" fill="url(#dark)" stroke-width="3.2"/>
      <polygon points="128,36 160,186 128,202 96,186" fill="url(#metal)" stroke-width="2.2"/>
      <ellipse cx="128" cy="110" rx="68" ry="18" stroke="#ffffff" stroke-width="2.5"/>
      <ellipse cx="128" cy="148" rx="54" ry="14" stroke="#9dc4e0" stroke-width="2"/>
    </g>
    """ + star(128, 56, 30, "#ffffff"),

    # 200203 雷链天枢 — 三叉特斯拉电弧塔
    "mod_200203": corner_ticks("#9dc4e0") + """
    <g stroke="#eef3f9" fill="none">
      <polygon points="94,220 114,104 142,104 162,220" fill="url(#dark)" stroke-width="3.2"/>
      <line x1="128" y1="46" x2="128" y2="112" stroke="#ffffff" stroke-width="5"/>
      <polyline points="56,74 88,118 168,118 200,74" stroke="url(#metal)" stroke-width="4.5"/>
      <!-- 闪电折线 -->
      <polyline points="56,74 96,52 128,76 164,48 200,74" stroke="#9dc4e0" stroke-width="4"/>
      <circle cx="128" cy="46" r="14" fill="#ffffff"/>
    </g>
    """ + star(128, 46, 26, "#9dc4e0"),

    # 200204 寒渊冰棱 — 浮空极寒棱晶炮
    "mod_200204": corner_ticks("#9dc4e0") + """
    <g stroke="#eef7ff" fill="none">
      <polygon points="128,22 176,120 128,232 80,120" fill="url(#ice)" stroke-width="3.2"/>
      <polygon points="52,96 86,128 52,168 38,132" fill="url(#dark)" stroke-width="2.5"/>
      <polygon points="204,96 218,132 204,168 170,128" fill="url(#dark)" stroke-width="2.5"/>
      <line x1="128" y1="22" x2="128" y2="232" stroke="#ffffff" stroke-width="2.5"/>
      <line x1="80" y1="120" x2="176" y2="120" stroke="#ffffff" stroke-width="2.5"/>
    </g>
    """ + star(128, 120, 26, "#ffffff"),

    # 200205 诛魔破城弩 — 超长双轨反装甲狙击轨道炮
    "mod_200205": corner_ticks("#e03e4d") + """
    <g stroke="#eef3f9" fill="none">
      <!-- 倾斜双轨狙击炮管 -->
      <polygon points="36,196 196,36 214,54 54,214" fill="url(#metal)" stroke-width="3"/>
      <polygon points="52,212 212,52 224,64 64,224" fill="url(#dark)" stroke-width="2.5"/>
      <line x1="32" y1="224" x2="228" y2="28" stroke="#ffffff" stroke-width="3.5"/>
      <!-- 支架与狙击瞄具 -->
      <polygon points="62,134 128,134 156,216 96,216" fill="url(#dark)" stroke-width="3"/>
      <circle cx="116" cy="116" r="24" stroke="#e03e4d" stroke-width="3"/>
    </g>
    """ + star(216, 40, 32, "#e03e4d"),

    # 200206 噬魂重炮 — 巨型黑曜迫击重炮
    "mod_200206": corner_ticks("#e03e4d") + """
    <g stroke="#f0f4fa" fill="none">
      <polygon points="44,186 212,186 226,222 30,222" fill="url(#dark)" stroke-width="3.2"/>
      <polygon points="74,56 182,56 200,186 56,186" fill="url(#dark)" stroke-width="3.5"/>
      <polygon points="94,76 162,76 172,164 84,164" fill="url(#metal)" stroke-width="2"/>
      <circle cx="128" cy="122" r="28" fill="#080a0e" stroke="#e03e4d" stroke-width="3.5"/>
      <line x1="60" y1="36" x2="196" y2="36" stroke="#ffffff" stroke-width="4"/>
    </g>
    """ + star(128, 122, 34, "#e03e4d"),

    # ==================== RELICS (ARCHITECTURAL ARTIFACTS, CHAMPAGNE-SILVER) ====================
    # 300001 残破玉玺 — 鎏金几何方印
    "relic_300001": corner_ticks("#cbb88e") + """
    <g stroke="#f5ecd8" fill="none">
      <polygon points="56,128 128,96 200,128 200,204 128,228 56,204" fill="url(#champagne)" stroke-width="3"/>
      <polygon points="56,128 128,156 200,128 128,96" fill="#f5ecd8" stroke="#303846" stroke-width="2"/>
      <polygon points="104,44 152,44 162,118 94,118" fill="url(#dark)" stroke="#f5ecd8" stroke-width="3"/>
      <line x1="128" y1="156" x2="128" y2="228" stroke="#303846" stroke-width="2.5"/>
    </g>
    """ + star(128, 76, 24, "#ffffff"),

    # 300002 易碎琉璃盏 — 薄刃晶玻璃圣杯
    "relic_300002": corner_ticks("#9dc4e0") + """
    <g stroke="#eef7ff" fill="none">
      <polygon points="62,48 194,48 166,144 90,144" fill="url(#ice)" stroke-width="3"/>
      <line x1="128" y1="144" x2="128" y2="206" stroke-width="4"/>
      <polygon points="80,206 176,206 190,224 66,224" fill="url(#metal)" stroke-width="2.5"/>
      <!-- 微妙易碎裂纹线 -->
      <polyline points="114,52 128,94 118,124 134,140" stroke="#ffffff" stroke-width="2.5"/>
    </g>
    """,

    # 300003 贪婪血玉 — 铁棘囚笼绯红玉核
    "relic_300003": corner_ticks("#e03e4d") + """
    <g stroke="#f0f4fa" fill="none">
      <polygon points="128,28 210,128 128,228 46,128" fill="url(#dark)" stroke-width="3.2"/>
      <circle cx="128" cy="128" r="46" fill="url(#crimson)" stroke="#ffffff" stroke-width="3"/>
      <line x1="58" y1="58" x2="198" y2="198" stroke="#ffffff" stroke-width="2.5"/>
      <line x1="198" y1="58" x2="58" y2="198" stroke="#ffffff" stroke-width="2.5"/>
    </g>
    """ + star(128, 128, 28, "#ffffff"),

    # 300004 招灾铜铃 — 尖塔青铜惊魂钟
    "relic_300004": corner_ticks("#cbb88e") + """
    <g stroke="#f5ecd8" fill="none">
      <circle cx="128" cy="48" r="16" stroke-width="3.5"/>
      <polygon points="94,68 162,68 206,196 50,196" fill="url(#champagne)" stroke-width="3.2"/>
      <line x1="68" y1="158" x2="188" y2="158" stroke="#0d1016" stroke-width="3.5"/>
      <circle cx="128" cy="212" r="14" fill="#e03e4d" stroke="#ffffff" stroke-width="2.5"/>
    </g>
    """,

    # 300005 青铜镇魂印 — 护壁铭文石碑
    "relic_300005": corner_ticks("#7ec8b0") + """
    <g stroke="#dff5ec" fill="none">
      <polygon points="74,32 182,32 198,224 58,224" fill="url(#dark)" stroke-width="3.2"/>
      <polygon points="92,54 164,54 174,202 82,202" fill="url(#metal)" stroke-width="2"/>
      <line x1="128" y1="74" x2="128" y2="182" stroke="#7ec8b0" stroke-width="6"/>
      <line x1="94" y1="116" x2="162" y2="116" stroke="#7ec8b0" stroke-width="6"/>
    </g>
    """,

    # 300006 虚空星核 — 禁保黑洞引力环
    "relic_300006": corner_ticks("#e03e4d") + """
    <g stroke="#eef3f9" fill="none">
      <ellipse cx="128" cy="128" rx="94" ry="30" transform="rotate(-28 128 128)" stroke="#ffffff" stroke-width="3"/>
      <ellipse cx="128" cy="128" rx="94" ry="30" transform="rotate(28 128 128)" stroke="#cbb88e" stroke-width="2.5"/>
      <circle cx="128" cy="128" r="38" fill="#050608" stroke="#ffffff" stroke-width="3.5"/>
    </g>
    """ + star(128, 128, 48, "#ffffff"),

    # 300007 双生灵璧 — 阴阳交错双环玉璧
    "relic_300007": corner_ticks("#cbb88e") + """
    <g stroke="#f5ecd8" fill="none">
      <circle cx="102" cy="128" r="56" stroke="url(#champagne)" stroke-width="14"/>
      <circle cx="154" cy="128" r="56" stroke="url(#metal)" stroke-width="14"/>
      <circle cx="102" cy="128" r="56" stroke="#ffffff" stroke-width="2"/>
      <circle cx="154" cy="128" r="56" stroke="#ffffff" stroke-width="2"/>
    </g>
    """ + star(128, 128, 22, "#ffffff"),

    # 300008 龙渊金印 — Boss 天价王冠重印
    "relic_300008": corner_ticks("#ece0c2") + """
    <g stroke="#ffffff" fill="none">
      <polygon points="44,114 82,42 128,82 174,42 212,114 192,216 64,216" fill="url(#champagne)" stroke-width="3.5"/>
      <polygon points="74,128 128,96 182,128 168,196 88,196" fill="url(#dark)" stroke="#f5ecd8" stroke-width="2.5"/>
    </g>
    """ + star(128, 146, 36, "#ffffff"),

    # 保险箱锁图标
    "vault_lock": """
    <g stroke="#ece0c2" fill="none">
      <path d="M84,116 L84,82 A44,44 0 0,1 172,82 L172,116" stroke-width="14" stroke-linecap="square"/>
      <rect x="54" y="116" width="148" height="106" fill="#0d1016" stroke="#ece0c2" stroke-width="10"/>
      <rect x="118" y="152" width="20" height="36" fill="#ece0c2" stroke="none"/>
    </g>
    """,
}


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    for name, body in ICONS.items():
        (OUT_DIR / f"{name}.svg").write_text(HEADER + body + "\n</svg>\n", encoding="utf-8")
    print(f"Generated {len(ICONS)} Point-Line-Plane component/relic SVGs in {OUT_DIR}")


if __name__ == "__main__":
    main()
