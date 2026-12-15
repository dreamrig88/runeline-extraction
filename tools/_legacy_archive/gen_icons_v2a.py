#!/usr/bin/env python3
"""
Generate 17 bespoke dark gilded neo-Chinese arcane SVG icons for Phase 2A
(10 new tactical modules + 7 new high-risk relics) matching the Phase 1 palette.
"""

from __future__ import annotations

from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "assets" / "icons"

ICONS: dict[str, str] = {
    # 200002 星跃中继核 (Star Relay Core - golden cyan 2-reach star node)
    "mod_200002.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">
  <rect x="6" y="6" width="116" height="116" rx="18" fill="#101424" stroke="#78d4ff" stroke-width="2.5"/>
  <circle cx="64" cy="64" r="44" fill="none" stroke="#d4a24c" stroke-width="2" stroke-dasharray="6 6"/>
  <polygon points="64,14 76,52 114,64 76,76 64,114 52,76 14,64 52,52" fill="#233754" stroke="#f5cf78" stroke-width="2.6"/>
  <circle cx="64" cy="64" r="14" fill="#99ecff" stroke="#ffffff" stroke-width="2"/>
  <circle cx="64" cy="18" r="4" fill="#ffe89e"/><circle cx="64" cy="110" r="4" fill="#ffe89e"/>
  <circle cx="18" cy="64" r="4" fill="#ffe89e"/><circle cx="110" cy="64" r="4" fill="#ffe89e"/>
</svg>""",

    # 200003 血祭魔炉 (Blood Altar Core - crimson sacrificial brazier)
    "mod_200003.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">
  <rect x="6" y="6" width="116" height="116" rx="18" fill="#1f0c14" stroke="#e63e5c" stroke-width="2.8"/>
  <polygon points="64,18 106,64 64,110 22,64" fill="#3a1020" stroke="#e5b152" stroke-width="3"/>
  <path d="M64 28 C82 52, 86 72, 64 96 C42 72, 46 52, 64 28 Z" fill="#e63956" stroke="#ffd88a" stroke-width="2.2"/>
  <circle cx="64" cy="64" r="11" fill="#fff0c4"/>
  <path d="M24 24 L42 42 M104 24 L86 42 M24 104 L42 86 M104 104 L86 86" stroke="#ff5c77" stroke-width="3" stroke-linecap="round"/>
</svg>""",

    # 200104 破甲蚀刻仪 (Armor Etcher - golden chisels piercing obsidian plate)
    "mod_200104.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">
  <rect x="6" y="6" width="116" height="116" rx="18" fill="#18121f" stroke="#e8a750" stroke-width="2.5"/>
  <path d="M28 32 H100 L90 82 L64 108 L38 82 Z" fill="#251c2e" stroke="#a690b8" stroke-width="2.5"/>
  <path d="M64 16 L76 62 L64 108 L52 62 Z" fill="#f5c962" stroke="#ffffff" stroke-width="1.8"/>
  <path d="M36 52 L92 78 M92 52 L36 78" stroke="#ff6b57" stroke-width="3.2" stroke-linecap="round"/>
</svg>""",

    # 200105 暴伤共鸣核 (Crit Resonator - sharp starburst diamond)
    "mod_200105.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">
  <rect x="6" y="6" width="116" height="116" rx="18" fill="#1f1312" stroke="#ffb84d" stroke-width="2.5"/>
  <polygon points="64,12 78,46 116,46 84,68 96,108 64,84 32,108 44,68 12,46 50,46" fill="#47211b" stroke="#ffd269" stroke-width="2.8"/>
  <polygon points="64,30 74,54 98,58 78,72 84,96 64,82 44,96 50,72 30,58 54,54" fill="#ff9436"/>
  <circle cx="64" cy="64" r="10" fill="#fff7d6"/>
</svg>""",

    # 200106 霜纹凝滞仪 (Frost Stasis Lens - icy hexagonal rune crystal)
    "mod_200106.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">
  <rect x="6" y="6" width="116" height="116" rx="18" fill="#0d1924" stroke="#6ce0ff" stroke-width="2.5"/>
  <polygon points="64,16 104,40 104,88 64,112 24,88 24,40" fill="#132e42" stroke="#85ebff" stroke-width="2.8"/>
  <path d="M64 16 V112 M24 40 L104 88 M104 40 L24 88" stroke="#c8f7ff" stroke-width="2.5"/>
  <circle cx="64" cy="64" r="15" fill="#47b8e8" stroke="#ffffff" stroke-width="2.2"/>
</svg>""",

    # 200107 猩红熔炉 (Crimson Smelter - blazing double-tier crucible)
    "mod_200107.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">
  <rect x="6" y="6" width="116" height="116" rx="18" fill="#210c14" stroke="#ff4d6d" stroke-width="2.8"/>
  <path d="M30 56 H98 L88 100 C85 108, 43 108, 40 100 Z" fill="#3b1220" stroke="#f5c962" stroke-width="3"/>
  <path d="M44 52 C42 30, 56 26, 64 14 C72 26, 86 30, 84 52 Z" fill="#ff4766" stroke="#ffe599" stroke-width="2.2"/>
  <path d="M54 52 C54 38, 60 34, 64 26 C68 34, 74 38, 74 52 Z" fill="#ffd966"/>
  <circle cx="52" cy="78" r="6" fill="#ff9e4a"/><circle cx="76" cy="78" r="6" fill="#ff9e4a"/>
</svg>""",

    # 200203 雷链天枢 (Arc Coil Spire - lightning coil spire)
    "mod_200203.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">
  <rect x="6" y="6" width="116" height="116" rx="18" fill="#101426" stroke="#76b8ff" stroke-width="2.5"/>
  <path d="M52 108 L60 44 H68 L76 108 Z" fill="#232c4a" stroke="#e5b85c" stroke-width="2.6"/>
  <circle cx="64" cy="34" r="14" fill="#9ae2ff" stroke="#ffffff" stroke-width="2.2"/>
  <polyline points="20,44 42,36 32,58 54,48" fill="none" stroke="#85e8ff" stroke-width="3.5" stroke-linejoin="round"/>
  <polyline points="108,44 86,36 96,58 74,48" fill="none" stroke="#85e8ff" stroke-width="3.5" stroke-linejoin="round"/>
  <path d="M36 108 H92" stroke="#d4a24c" stroke-width="5" stroke-linecap="round"/>
</svg>""",

    # 200204 寒渊冰棱 (Glacial Shard - floating frost spear turret)
    "mod_200204.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">
  <rect x="6" y="6" width="116" height="116" rx="18" fill="#0d1b26" stroke="#5ed8ff" stroke-width="2.5"/>
  <polygon points="64,14 82,54 64,112 46,54" fill="#3bc6f5" stroke="#e5fbff" stroke-width="2.6"/>
  <polygon points="34,42 46,66 34,90 22,66" fill="#1d6d96" stroke="#9beeff" stroke-width="2"/>
  <polygon points="94,42 106,66 94,90 82,66" fill="#1d6d96" stroke="#9beeff" stroke-width="2"/>
  <circle cx="64" cy="54" r="8" fill="#ffffff"/>
</svg>""",

    # 200205 诛魔破城弩 (Siege Railgun - heavy golden obsidian rail cannon)
    "mod_200205.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">
  <rect x="6" y="6" width="116" height="116" rx="18" fill="#1a121b" stroke="#f5c962" stroke-width="2.8"/>
  <rect x="44" y="22" width="12" height="72" rx="4" fill="#2e2133" stroke="#e8b854" stroke-width="2.5"/>
  <rect x="72" y="22" width="12" height="72" rx="4" fill="#2e2133" stroke="#e8b854" stroke-width="2.5"/>
  <line x1="64" y1="14" x2="64" y2="98" stroke="#ff5c72" stroke-width="5"/>
  <line x1="64" y1="14" x2="64" y2="98" stroke="#fff2c2" stroke-width="2"/>
  <rect x="30" y="90" width="68" height="18" rx="6" fill="#3a232e" stroke="#f5c962" stroke-width="2.5"/>
</svg>""",

    # 200206 噬魂重炮 (Soul Cannon - crimson-violet mortar absorbing soul wisps)
    "mod_200206.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">
  <rect x="6" y="6" width="116" height="116" rx="18" fill="#1b0e1e" stroke="#c85cff" stroke-width="2.6"/>
  <circle cx="64" cy="64" r="36" fill="#2f1438" stroke="#f0be5e" stroke-width="3"/>
  <circle cx="64" cy="64" r="21" fill="#9c2ef0" stroke="#ffb8f4" stroke-width="2.2"/>
  <circle cx="64" cy="64" r="9" fill="#fff0ff"/>
  <path d="M64 16 L72 30 H56 Z M64 112 L72 98 H56 Z M16 64 L30 56 V72 Z M112 64 L98 56 V72 Z" fill="#f5c962"/>
</svg>""",

    # 300002 易碎琉璃盏 (Fragile Chalice)
    "relic_300002.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">
  <rect x="6" y="6" width="116" height="116" rx="18" fill="#101c24" stroke="#80ecff" stroke-width="2.5"/>
  <path d="M36 28 H92 L82 68 C78 80, 50 80, 46 68 Z" fill="#2c84a8" fill-opacity="0.55" stroke="#c4f8ff" stroke-width="3"/>
  <line x1="64" y1="76" x2="64" y2="104" stroke="#f5cf78" stroke-width="5"/>
  <rect x="44" y="102" width="40" height="8" rx="4" fill="#f5cf78"/>
  <polyline points="54,32 62,48 56,58 68,72" fill="none" stroke="#ffe599" stroke-width="2"/>
</svg>""",

    # 300003 贪婪血玉 (Greed Blood Jade)
    "relic_300003.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">
  <rect x="6" y="6" width="116" height="116" rx="18" fill="#210d14" stroke="#ff4d6d" stroke-width="2.8"/>
  <polygon points="64,16 96,42 88,100 64,114 40,100 32,42" fill="#a81d38" stroke="#f5c962" stroke-width="3"/>
  <polygon points="64,32 80,50 74,88 64,98 54,88 48,50" fill="#ff3b5c" stroke="#ffd899" stroke-width="2"/>
  <circle cx="64" cy="60" r="9" fill="#210d14" stroke="#ffe8a3" stroke-width="2"/>
</svg>""",

    # 300004 招灾铜铃 (Calamity Bell)
    "relic_300004.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">
  <rect x="6" y="6" width="116" height="116" rx="18" fill="#1e1510" stroke="#e5a445" stroke-width="2.5"/>
  <circle cx="64" cy="24" r="8" fill="none" stroke="#f5cf78" stroke-width="3.5"/>
  <path d="M40 44 C40 28, 88 28, 88 44 L98 92 H30 Z" fill="#6b441c" stroke="#f5cf78" stroke-width="3"/>
  <circle cx="64" cy="96" r="10" fill="#ff5470" stroke="#ffe599" stroke-width="2.2"/>
  <path d="M48 62 H80 M64 48 V78" stroke="#ff6e85" stroke-width="2.6"/>
</svg>""",

    # 300005 青铜镇魂印 (Warding Seal)
    "relic_300005.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">
  <rect x="6" y="6" width="116" height="116" rx="18" fill="#101f1b" stroke="#62e3a8" stroke-width="2.5"/>
  <rect x="28" y="28" width="72" height="72" rx="12" fill="#1b4238" stroke="#e8bc5c" stroke-width="3.2"/>
  <path d="M64 40 V88 M40 64 H88" stroke="#85ffcb" stroke-width="8" stroke-linecap="round"/>
  <circle cx="64" cy="64" r="10" fill="#ffe699"/>
</svg>""",

    # 300006 虚空星核 (Void Star Core - uninsurable purple-gold star)
    "relic_300006.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">
  <rect x="6" y="6" width="116" height="116" rx="18" fill="#150d24" stroke="#b96eff" stroke-width="2.8"/>
  <circle cx="64" cy="64" r="38" fill="none" stroke="#c882ff" stroke-width="2.5" stroke-dasharray="10 6"/>
  <ellipse cx="64" cy="64" rx="44" ry="16" transform="rotate(-28 64 64)" fill="none" stroke="#f5cf78" stroke-width="2.8"/>
  <circle cx="64" cy="64" r="18" fill="#2e134f" stroke="#e5b3ff" stroke-width="3"/>
  <circle cx="64" cy="64" r="7" fill="#ffffff"/>
</svg>""",

    # 300007 双生灵璧 (Twin Spirit Disc - paired jade rings)
    "relic_300007.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">
  <rect x="6" y="6" width="116" height="116" rx="18" fill="#0f1d1c" stroke="#5ce6c6" stroke-width="2.5"/>
  <circle cx="48" cy="64" r="28" fill="#18574c" stroke="#75ffd9" stroke-width="3.2"/>
  <circle cx="48" cy="64" r="10" fill="#0f1d1c" stroke="#f5cf78" stroke-width="2.2"/>
  <circle cx="80" cy="64" r="28" fill="#1f4c5e" fill-opacity="0.85" stroke="#f5cf78" stroke-width="3.2"/>
  <circle cx="80" cy="64" r="10" fill="#0f1d1c" stroke="#75ffd9" stroke-width="2.2"/>
</svg>""",

    # 300008 龙渊金印 (Dragon Abyss Seal - imperial boss treasure)
    "relic_300008.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">
  <rect x="6" y="6" width="116" height="116" rx="18" fill="#21160d" stroke="#ffe07d" stroke-width="3.2"/>
  <polygon points="64,14 106,36 98,96 64,114 30,96 22,36" fill="#5e3a10" stroke="#ffe285" stroke-width="3.2"/>
  <polygon points="64,28 90,46 84,88 64,100 44,88 38,46" fill="#d99a26" stroke="#fff6cc" stroke-width="2.2"/>
  <path d="M50 56 L64 42 L78 56 L64 84 Z" fill="#fff3b8" stroke="#c9384a" stroke-width="2.4"/>
</svg>""",
}


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for fname, svg in ICONS.items():
        (OUT / fname).write_text(svg.strip() + "\n", encoding="utf-8")
    print(f"Generated {len(ICONS)} Phase 2A icons in {OUT}")


if __name__ == "__main__":
    main()
