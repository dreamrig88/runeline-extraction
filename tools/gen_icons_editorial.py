#!/usr/bin/env python3
"""
彻底「去 AI 味」的 25 枚实体物理机械 / 科学仪器 / 古物图鉴图标（256x256 矢量 SVG）。
风格：深蓝互动档案图鉴 × 版画手绘墨线（#0d0f14 粗外轮廓 + 细节机械排线 + #f5f4ef 纸白立体面 + 局部克莱因蓝/档案冷金/版画朱红印色）。
彻底杜绝“对称发光菱形 + 四角框 + AI 四角星”套路，每一件都是可一眼辨认的真实物理物件！
"""
from __future__ import annotations
from pathlib import Path

OUT_DIR = Path(__file__).resolve().parent.parent / "assets" / "icons"

HEADER = """<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256">
  <defs>
    <pattern id="hatch" width="8" height="8" patternUnits="userSpaceOnUse" patternTransform="rotate(45)">
      <line x1="0" y1="0" x2="0" y2="8" stroke="#0d0f14" stroke-width="1.6" opacity="0.24"/>
    </pattern>
    <pattern id="dots" width="7" height="7" patternUnits="userSpaceOnUse">
      <circle cx="3.5" cy="3.5" r="1.4" fill="#1430ff" opacity="0.55"/>
    </pattern>
    <pattern id="dots_ink" width="7" height="7" patternUnits="userSpaceOnUse">
      <circle cx="3.5" cy="3.5" r="1.3" fill="#0d0f14" opacity="0.30"/>
    </pattern>
  </defs>
"""

ICONS: dict[str, str] = {
    # ==================== TIER 0: SOURCES (REAL GENERATORS & RELAYS) ====================
    # 200001 灵石炉 — 复古工业铜圈蒸汽/电弧发电机（横置圆筒锅炉 + 压力表 + 排气管 + 线圈）
    "mod_200001": """
    <g stroke="#0d0f14" stroke-linecap="square" stroke-linejoin="miter">
      <!-- 偏移克莱因蓝版画色块底衬 -->
      <rect x="44" y="96" width="142" height="92" fill="#1430ff" opacity="0.18" stroke="none"/>
      <!-- 铁质底座与铆接支脚 -->
      <rect x="34" y="186" width="188" height="22" fill="#161922" stroke-width="4.5"/>
      <rect x="52" y="172" width="26" height="14" fill="#d8d7d0" stroke-width="4"/>
      <rect x="166" y="172" width="26" height="14" fill="#d8d7d0" stroke-width="4"/>
      <!-- 右侧排烟铜管 -->
      <path d="M188,108 L188,52 L212,52 L212,118" fill="#d8d7d0" stroke-width="4.5"/>
      <rect x="182" y="42" width="36" height="12" fill="#1430ff" stroke-width="4"/>
      <!-- 横置圆柱发电机主体 -->
      <rect x="38" y="90" width="154" height="84" rx="14" fill="#f5f4ef" stroke-width="5"/>
      <rect x="38" y="132" width="154" height="42" rx="8" fill="url(#hatch)" stroke="none"/>
      <!-- 绕线电磁线圈带 -->
      <rect x="66" y="86" width="22" height="92" fill="#1430ff" stroke-width="4"/>
      <rect x="102" y="86" width="22" height="92" fill="#1430ff" stroke-width="4"/>
      <line x1="77" y1="88" x2="77" y2="176" stroke="#f5f4ef" stroke-width="2"/>
      <line x1="113" y1="88" x2="113" y2="176" stroke="#f5f4ef" stroke-width="2"/>
      <!-- 顶部圆盘气压仪表 -->
      <line x1="154" y1="90" x2="154" y2="72" stroke-width="5"/>
      <circle cx="154" cy="54" r="22" fill="#f5f4ef" stroke-width="4.5"/>
      <line x1="154" y1="54" x2="167" y2="43" stroke="#d12638" stroke-width="3.5"/>
      <circle cx="154" cy="54" r="4" fill="#0d0f14"/>
      <!-- 左侧飞轮 -->
      <ellipse cx="38" cy="132" rx="14" ry="34" fill="#d8d7d0" stroke-width="4.5"/>
    </g>
    """,

    # 200002 星跃中继核 — 复古玻璃真空电子管 + 无线电发射桅杆 (reach=2)
    "mod_200002": """
    <g stroke="#0d0f14" stroke-linejoin="miter">
      <!-- 电波扩散弧线 -->
      <path d="M52,64 A86,86 0 0,1 204,64" fill="none" stroke="#1430ff" stroke-width="4" stroke-dasharray="14 8"/>
      <path d="M74,84 A60,60 0 0,1 182,84" fill="none" stroke="#1430ff" stroke-width="3.5"/>
      <!-- 底部金属基座与插针 -->
      <rect x="74" y="182" width="108" height="28" fill="#161922" stroke-width="4.5"/>
      <line x1="94" y1="210" x2="94" y2="230" stroke-width="6"/>
      <line x1="128" y1="210" x2="128" y2="230" stroke-width="6"/>
      <line x1="162" y1="210" x2="162" y2="230" stroke-width="6"/>
      <!-- 玻璃真空三极管外罩 -->
      <path d="M84,182 L84,96 C84,58 172,58 172,96 L172,182 Z" fill="#f5f4ef" stroke-width="5"/>
      <path d="M132,68 C158,72 170,86 170,104 L170,180 L132,180 Z" fill="url(#dots)" stroke="none"/>
      <!-- 内部电极栅格与灯丝 -->
      <rect x="106" y="102" width="44" height="58" fill="#d8d7d0" stroke-width="3.5"/>
      <line x1="106" y1="120" x2="150" y2="120" stroke-width="2.5"/>
      <line x1="106" y1="138" x2="150" y2="138" stroke-width="2.5"/>
      <polyline points="116,180 116,112 128,94 140,112 140,180" fill="none" stroke="#1430ff" stroke-width="4.5"/>
      <!-- 顶部尖端天线针 -->
      <line x1="128" y1="64" x2="128" y2="26" stroke-width="4.5"/>
      <circle cx="128" cy="26" r="8" fill="#1430ff" stroke-width="3.5"/>
    </g>
    """,

    # 200003 血祭魔炉 — 锻铁三足香炉/祭祀铁盆与悬链
    "mod_200003": """
    <g stroke="#0d0f14" stroke-linejoin="miter">
      <!-- 顶部提环与三条悬链 -->
      <circle cx="128" cy="30" r="12" fill="#f5f4ef" stroke-width="4.5"/>
      <line x1="120" y1="40" x2="62" y2="118" stroke-width="4" stroke-dasharray="10 6"/>
      <line x1="136" y1="40" x2="194" y2="118" stroke-width="4" stroke-dasharray="10 6"/>
      <!-- 跃动朱红祭火剪影 -->
      <path d="M90,118 C88,82 116,78 124,48 C138,76 168,78 166,118 Z" fill="#d12638" stroke-width="4.5"/>
      <path d="M108,118 C110,98 124,94 128,76 C136,94 146,100 146,118 Z" fill="#f5f4ef" stroke-width="3"/>
      <!-- 厚重锻铁炉钵 -->
      <path d="M46,118 L210,118 L188,184 L68,184 Z" fill="#161922" stroke-width="5"/>
      <rect x="40" y="114" width="176" height="16" fill="#d8d7d0" stroke-width="4.5"/>
      <line x1="78" y1="154" x2="178" y2="154" stroke="#f5f4ef" stroke-width="3"/>
      <!-- 铸铁三足 -->
      <polygon points="78,184 58,230 78,230 94,184" fill="#d8d7d0" stroke-width="4"/>
      <polygon points="178,184 198,230 178,230 162,184" fill="#d8d7d0" stroke-width="4"/>
      <rect x="118" y="184" width="20" height="36" fill="#161922" stroke-width="4"/>
    </g>
    """,

    # ==================== TIER 1: CATALYSTS & REFINERS (REAL LAB & CLOCKWORK INSTRUMENTS) ====================
    # 200101 聚灵棱镜 — 光学实验室黄铜支架三棱镜分光仪
    "mod_200101": """
    <g stroke="#0d0f14" stroke-linejoin="miter">
      <!-- 入射光与克莱因蓝折射光带 -->
      <line x1="16" y1="138" x2="94" y2="116" stroke="#0d0f14" stroke-width="5"/>
      <polygon points="154,104 242,76 242,108 164,124" fill="#1430ff" stroke="none"/>
      <line x1="154" y1="104" x2="242" y2="76" stroke="#0d0f14" stroke-width="3"/>
      <line x1="164" y1="124" x2="242" y2="108" stroke="#0d0f14" stroke-width="3"/>
      <!-- 实验台基座与旋钮立柱 -->
      <polygon points="62,224 194,224 182,202 74,202" fill="#161922" stroke-width="4.5"/>
      <rect x="120" y="158" width="16" height="44" fill="#d8d7d0" stroke-width="4"/>
      <circle cx="144" cy="182" r="10" fill="#b59f47" stroke-width="3.5"/>
      <!-- 倾斜安装的实心光学三棱镜（3/4 立体面！） -->
      <polygon points="122,42 184,158 76,158" fill="#f5f4ef" stroke-width="5"/>
      <polygon points="122,42 184,158 152,158 112,74" fill="url(#dots)" stroke="none"/>
      <line x1="122" y1="42" x2="146" y2="158" stroke-width="3"/>
      <!-- 夹具卡口 -->
      <rect x="108" y="152" width="40" height="14" fill="#b59f47" stroke-width="3.5"/>
    </g>
    """,

    # 200102 疾风调谐器 — 深蓝互动标志性机械怀表外露咬合齿轮组
    "mod_200102": """
    <g stroke="#0d0f14" stroke-linejoin="miter">
      <!-- 大主齿轮（左下偏移构图） -->
      <circle cx="102" cy="146" r="64" fill="#f5f4ef" stroke-width="5"/>
      <circle cx="102" cy="146" r="44" fill="url(#hatch)" stroke-width="3.5"/>
      <circle cx="102" cy="146" r="20" fill="#1430ff" stroke-width="4"/>
      <!-- 齿轮外齿 -->
      <g fill="#f5f4ef" stroke-width="4">
        <rect x="94" y="68" width="16" height="16"/><rect x="94" y="208" width="16" height="16"/>
        <rect x="24" y="138" width="16" height="16"/><rect x="164" y="138" width="16" height="16"/>
      </g>
      <line x1="102" y1="102" x2="102" y2="190" stroke-width="4"/>
      <line x1="58" y1="146" x2="146" y2="146" stroke-width="4"/>
      <!-- 右上咬合副齿轮 -->
      <circle cx="182" cy="84" r="38" fill="#d8d7d0" stroke-width="4.5"/>
      <circle cx="182" cy="84" r="14" fill="#0d0f14" stroke-width="3"/>
      <!-- 表盘指针与调谐游丝 -->
      <line x1="102" y1="146" x2="154" y2="96" stroke="#d12638" stroke-width="5"/>
      <path d="M174,142 L226,142 L214,202 L174,202" fill="none" stroke="#1430ff" stroke-width="4"/>
    </g>
    """,

    # 200103 炼金坩埚 — 经典玻璃鹅颈曲颈蒸馏烧瓶 + 铁架台 + 酒精灯
    "mod_200103": """
    <g stroke="#0d0f14" stroke-linejoin="miter">
      <!-- 实验铁架台 -->
      <line x1="46" y1="42" x2="46" y2="218" stroke-width="6"/>
      <rect x="28" y="212" width="198" height="16" fill="#161922" stroke-width="4.5"/>
      <line x1="46" y1="150" x2="162" y2="150" stroke-width="5"/>
      <!-- 酒精灯底座与火苗 -->
      <path d="M84,212 L94,182 L134,182 L144,212 Z" fill="#d8d7d0" stroke-width="4"/>
      <path d="M114,178 C104,166 112,158 114,152 C120,160 124,168 114,178 Z" fill="#b59f47" stroke-width="3"/>
      <!-- 曲颈玻璃蒸馏瓶 (Alembic Retort) -->
      <path d="M114,58 C144,58 168,78 192,118 L224,168 L210,176 L176,126 C164,108 156,102 152,116 C158,136 144,158 114,158 C84,158 68,136 68,108 C68,78 88,58 114,58 Z" fill="#f5f4ef" stroke-width="5"/>
      <!-- 瓶内炼金溶液液面（档案冷金！） -->
      <path d="M74,118 L150,118 C146,142 132,154 114,154 C92,154 78,140 74,118 Z" fill="#b59f47" stroke-width="3.5"/>
      <!-- 滴落液珠 -->
      <circle cx="222" cy="192" r="7" fill="#1430ff" stroke-width="3"/>
    </g>
    """,

    # 200104 破甲蚀刻仪 — 工业液压螺旋钻头 / 钨钢穿甲凿
    "mod_200104": """
    <g stroke="#0d0f14" stroke-linejoin="miter">
      <!-- 顶部气动液压缸外壳 -->
      <rect x="74" y="28" width="108" height="62" fill="#161922" stroke-width="5"/>
      <rect x="92" y="42" width="72" height="20" fill="#1430ff" stroke-width="3"/>
      <!-- 钻夹头 -->
      <polygon points="88,90 168,90 156,122 100,122" fill="#d8d7d0" stroke-width="4.5"/>
      <!-- 实心螺旋钨钢钻头 -->
      <polygon points="104,122 152,122 128,232" fill="#f5f4ef" stroke-width="5"/>
      <!-- 螺旋切削刃斜槽 -->
      <polygon points="106,134 150,126 146,144 108,152" fill="#161922" stroke="none"/>
      <polygon points="112,166 144,158 140,174 116,182" fill="#161922" stroke="none"/>
      <polygon points="118,194 138,188 134,202 122,208" fill="#1430ff" stroke="none"/>
      <!-- 侧边游标卡尺标线 -->
      <line x1="196" y1="90" x2="196" y2="226" stroke="#1430ff" stroke-width="3"/>
      <line x1="186" y1="122" x2="206" y2="122" stroke="#1430ff" stroke-width="3"/>
      <line x1="186" y1="226" x2="206" y2="226" stroke="#1430ff" stroke-width="3"/>
    </g>
    """,

    # 200105 暴伤共鸣核 — 声学黄铜音叉 + 木质共鸣箱 + 示波正弦波
    "mod_200105": """
    <g stroke="#0d0f14" stroke-linejoin="miter">
      <!-- 底部木质声学共鸣箱 -->
      <rect x="44" y="176" width="168" height="46" fill="#d8d7d0" stroke-width="5"/>
      <rect x="44" y="176" width="168" height="16" fill="#f5f4ef" stroke-width="3.5"/>
      <ellipse cx="128" cy="204" rx="20" ry="10" fill="#161922"/>
      <!-- 示波器波纹背景 -->
      <path d="M24,96 Q48,54 72,96 T120,96 T168,96 T216,96" fill="none" stroke="#1430ff" stroke-width="4"/>
      <!-- 实体金属 U 型音叉 -->
      <path d="M88,36 L104,36 L104,114 C104,132 152,132 152,114 L152,36 L168,36 L168,116 C168,144 146,154 136,156 L136,176 L120,176 L120,156 C110,154 88,144 88,116 Z" fill="#f5f4ef" stroke-width="5"/>
      <rect x="88" y="36" width="16" height="32" fill="#d12638" stroke-width="3.5"/>
      <rect x="152" y="36" width="16" height="32" fill="#d12638" stroke-width="3.5"/>
    </g>
    """,

    # 200106 霜纹凝滞仪 — 液氮杜瓦高压低温钢瓶 + 红色手轮阀门 + 冷气管
    "mod_200106": """
    <g stroke="#0d0f14" stroke-linejoin="miter">
      <!-- 克莱因蓝冷气网点底 -->
      <rect x="46" y="76" width="164" height="122" fill="url(#dots)" stroke="none"/>
      <!-- 高压圆筒低温钢瓶 -->
      <path d="M74,98 C74,72 154,72 154,98 L154,218 L74,218 Z" fill="#f5f4ef" stroke-width="5"/>
      <rect x="74" y="128" width="80" height="44" fill="#1430ff" stroke-width="4"/>
      <line x1="88" y1="146" x2="140" y2="146" stroke="#f5f4ef" stroke-width="3"/>
      <line x1="88" y1="158" x2="124" y2="158" stroke="#f5f4ef" stroke-width="3"/>
      <!-- 顶部压力阀门与手轮 -->
      <rect x="104" y="48" width="20" height="28" fill="#d8d7d0" stroke-width="4"/>
      <rect x="82" y="38" width="64" height="12" fill="#161922" stroke-width="4"/>
      <!-- 右侧冷凝管与压力表 -->
      <path d="M154,104 L196,104 L196,192 L154,192" fill="none" stroke="#0d0f14" stroke-width="5"/>
      <circle cx="196" cy="144" r="22" fill="#f5f4ef" stroke-width="4.5"/>
      <line x1="196" y1="144" x2="184" y2="132" stroke="#1430ff" stroke-width="4"/>
    </g>
    """,

    # 200107 猩红熔炉 — 重工业吊钩倾斜钢水浇注包
    "mod_200107": """
    <g stroke="#0d0f14" stroke-linejoin="miter">
      <!-- 龙门吊臂与挂钩 -->
      <line x1="112" y1="20" x2="112" y2="66" stroke-width="6"/>
      <path d="M62,126 L62,66 L162,66 L162,118" fill="none" stroke-width="5"/>
      <!-- 倾斜铁水熔炉罐 -->
      <g transform="rotate(18 112 132)">
        <path d="M66,94 L158,94 L148,194 L76,194 Z" fill="#161922" stroke-width="5"/>
        <rect x="62" y="88" width="100" height="16" fill="#d8d7d0" stroke-width="4"/>
        <rect x="74" y="132" width="76" height="14" fill="#f5f4ef" stroke-width="3"/>
      </g>
      <!-- 倾倒出的朱红熔岩流 -->
      <path d="M156,116 C188,122 198,148 198,218 L220,218 C220,144 204,108 162,102 Z" fill="#d12638" stroke-width="4.5"/>
      <rect x="176" y="212" width="60" height="14" fill="#d12638" stroke-width="4"/>
    </g>
    """,

    # ==================== TIER 2: TURRETS (AUTHENTIC SIDE-PROFILE MECHANICAL WEAPONS) ====================
    # 200201 裂空弩炮 — 侧面写实机械绞盘重型床弩（非对称实体兵器！）
    "mod_200201": """
    <g stroke="#0d0f14" stroke-linejoin="miter">
      <!-- 倾斜弩身木铁架 -->
      <polygon points="36,164 218,100 226,122 44,186" fill="#f5f4ef" stroke-width="5"/>
      <!-- 钢制弓臂与绞弦 -->
      <path d="M168,54 Q188,112 204,174" fill="none" stroke="#161922" stroke-width="10"/>
      <line x1="168" y1="54" x2="72" y2="162" stroke="#1430ff" stroke-width="3.5"/>
      <line x1="204" y1="174" x2="72" y2="162" stroke="#1430ff" stroke-width="3.5"/>
      <!-- 装填中的克莱因蓝破空弩箭 -->
      <line x1="64" y1="164" x2="234" y2="104" stroke="#1430ff" stroke-width="6"/>
      <polygon points="244,100 214,96 224,118" fill="#1430ff" stroke-width="3.5"/>
      <!-- 底部三脚炮架与绞盘轮 -->
      <circle cx="62" cy="176" r="18" fill="#d8d7d0" stroke-width="4.5"/>
      <polygon points="114,158 142,158 168,224 148,224 128,176 104,224 84,224" fill="#161922" stroke-width="4.5"/>
    </g>
    """,

    # 200202 蚀炎阵塔 — 雷达抛物面定向热能微波碟炮
    "mod_200202": """
    <g stroke="#0d0f14" stroke-linejoin="miter">
      <!-- 炮塔基座与倾斜液压臂 -->
      <polygon points="56,226 184,226 168,186 72,186" fill="#161922" stroke-width="5"/>
      <rect x="98" y="138" width="26" height="52" fill="#d8d7d0" stroke-width="4.5"/>
      <!-- 抛物面反射锅盖（朝右上发射！） -->
      <path d="M62,74 C38,128 74,178 134,178 L174,64 C132,38 82,42 62,74 Z" fill="#f5f4ef" stroke-width="5"/>
      <path d="M74,82 C58,122 86,158 128,162 L156,74 Z" fill="url(#hatch)" stroke-width="3"/>
      <!-- 焦点馈源支架与发射头 -->
      <line x1="108" y1="112" x2="188" y2="76" stroke-width="5"/>
      <line x1="138" y1="158" x2="188" y2="76" stroke-width="3.5"/>
      <circle cx="192" cy="74" r="16" fill="#d12638" stroke-width="4"/>
      <!-- 辐射热波弧 -->
      <path d="M206,42 A42,42 0 0,1 226,102" fill="none" stroke="#d12638" stroke-width="4"/>
    </g>
    """,

    # 200203 雷链天枢 — 真实陶瓷伞裙高压绝缘子电弧塔（范德格拉夫球）
    "mod_200203": """
    <g stroke="#0d0f14" stroke-linejoin="miter">
      <!-- 重型接地底座 -->
      <polygon points="62,226 194,226 178,194 78,194" fill="#161922" stroke-width="5"/>
      <!-- 陶瓷伞裙绝缘塔身 -->
      <rect x="114" y="88" width="28" height="106" fill="#f5f4ef" stroke-width="4.5"/>
      <rect x="86" y="114" width="84" height="14" rx="5" fill="#d8d7d0" stroke-width="4"/>
      <rect x="80" y="142" width="96" height="14" rx="5" fill="#d8d7d0" stroke-width="4"/>
      <rect x="74" y="170" width="108" height="14" rx="5" fill="#d8d7d0" stroke-width="4"/>
      <!-- 顶部高压金属放电球 -->
      <circle cx="128" cy="64" r="32" fill="#f5f4ef" stroke-width="5"/>
      <path d="M128,32 A32,32 0 0,1 160,64 L128,64 Z" fill="url(#dots)" stroke="none"/>
      <!-- 真实克莱因蓝高压拉弧 -->
      <polyline points="158,56 196,42 184,70 232,54" fill="none" stroke="#1430ff" stroke-width="5.5"/>
      <polyline points="98,66 56,52 68,80 26,68" fill="none" stroke="#1430ff" stroke-width="5"/>
    </g>
    """,

    # 200204 寒渊冰棱 — 侧面带散热鳍片与液氮罐的低温冻结炮
    "mod_200204": """
    <g stroke="#0d0f14" stroke-linejoin="miter">
      <!-- 后部炮机匣与挂装蓝瓶液氮罐 -->
      <rect x="26" y="94" width="94" height="62" fill="#161922" stroke-width="5"/>
      <rect x="44" y="156" width="66" height="44" rx="8" fill="#1430ff" stroke-width="4.5"/>
      <line x1="58" y1="178" x2="96" y2="178" stroke="#f5f4ef" stroke-width="3.5"/>
      <!-- 长身制冷散热片炮管 -->
      <rect x="120" y="106" width="110" height="34" fill="#f5f4ef" stroke-width="5"/>
      <rect x="138" y="92" width="10" height="62" fill="#d8d7d0" stroke-width="3.5"/>
      <rect x="160" y="92" width="10" height="62" fill="#d8d7d0" stroke-width="3.5"/>
      <rect x="182" y="92" width="10" height="62" fill="#d8d7d0" stroke-width="3.5"/>
      <!-- 炮口喷出几何冰晶雾 -->
      <polygon points="228,122 246,96 246,148" fill="#1430ff" opacity="0.75" stroke="#0d0f14" stroke-width="3"/>
      <!-- 支腿 -->
      <line x1="128" y1="140" x2="152" y2="220" stroke-width="6"/>
      <line x1="118" y1="140" x2="98" y2="220" stroke-width="5"/>
    </g>
    """,

    # 200205 诛魔破城弩 — 超长双轨反装甲科幻电磁狙击轨道炮（45°侧影！）
    "mod_200205": """
    <g stroke="#0d0f14" stroke-linejoin="miter">
      <!-- 炮塔后座机匣 -->
      <polygon points="24,186 92,118 128,154 60,222" fill="#161922" stroke-width="5"/>
      <!-- 上下双平行电磁加速导轨（斜伸向右上！） -->
      <polygon points="82,126 218,24 230,38 94,140" fill="#f5f4ef" stroke-width="4.5"/>
      <polygon points="104,154 240,52 248,64 112,166" fill="#d8d7d0" stroke-width="4.5"/>
      <!-- 导轨间克莱因蓝磁轨线圈 -->
      <line x1="94" y1="142" x2="232" y2="40" stroke="#1430ff" stroke-width="8"/>
      <!-- 顶部光学狙击瞄具 -->
      <polygon points="62,102 128,54 138,68 72,116" fill="#d12638" stroke-width="4"/>
      <!-- 折叠重型双脚架 -->
      <line x1="138" y1="152" x2="172" y2="226" stroke-width="6"/>
      <line x1="120" y1="166" x2="122" y2="226" stroke-width="6"/>
      <line x1="106" y1="226" x2="188" y2="226" stroke-width="5"/>
    </g>
    """,

    # 200206 噬魂重炮 — 重型攻城臼炮/舰载大口径迫击炮
    "mod_200206": """
    <g stroke="#0d0f14" stroke-linejoin="miter">
      <!-- 粗短厚重上扬炮管 -->
      <g transform="rotate(-32 128 134)">
        <rect x="64" y="88" width="142" height="58" fill="#161922" stroke-width="5"/>
        <rect x="184" y="80" width="26" height="74" fill="#d8d7d0" stroke-width="4.5"/>
        <!-- 液压制退器圆筒 -->
        <rect x="86" y="146" width="96" height="20" fill="#f5f4ef" stroke-width="4"/>
        <rect x="108" y="102" width="44" height="28" fill="#d12638" stroke-width="3.5"/>
      </g>
      <!-- 铆接重型弧形炮架与大铁轮 -->
      <polygon points="48,176 196,176 218,222 34,222" fill="#d8d7d0" stroke-width="5"/>
      <circle cx="116" cy="196" r="34" fill="#f5f4ef" stroke-width="5"/>
      <circle cx="116" cy="196" r="12" fill="#161922" stroke-width="4"/>
    </g>
    """,

    # ==================== RELICS (MUSEUM / BLUEPOCH ARCHIVAL ANTIQUE OBJECTS) ====================
    # 300001 残破玉玺 — 3/4 透视古董石印章 + 印纽 + 丝穗红印面
    "relic_300001": """
    <g stroke="#0d0f14" stroke-linejoin="miter">
      <!-- 档案冷金印色底块 -->
      <rect x="40" y="114" width="146" height="104" fill="#b59f47" opacity="0.28" stroke="none"/>
      <!-- 丝绳系带 -->
      <path d="M148,74 C194,74 210,114 198,162" fill="none" stroke="#d12638" stroke-width="5"/>
      <polygon points="198,162 186,196 210,196" fill="#d12638" stroke-width="3.5"/>
      <!-- 方形石印主体（3/4 立体） -->
      <polygon points="56,126 128,96 192,126 192,202 128,228 56,202" fill="#f5f4ef" stroke-width="5"/>
      <polygon points="128,154 192,126 192,202 128,228" fill="url(#hatch)" stroke-width="3.5"/>
      <polygon points="56,126 128,96 192,126 128,154" fill="#d8d7d0" stroke-width="4"/>
      <!-- 底部朱红印泥边 -->
      <polygon points="56,192 128,216 192,192 192,204 128,228 56,204" fill="#d12638" stroke-width="3.5"/>
      <!-- 顶部雕刻瑞兽印纽 -->
      <path d="M98,116 L98,64 C98,42 152,42 152,64 L152,116 Z" fill="#b59f47" stroke-width="4.5"/>
      <circle cx="125" cy="76" r="10" fill="#f5f4ef" stroke-width="3.5"/>
    </g>
    """,

    # 300002 易碎琉璃盏 — 纤细古玻璃高脚圣杯 + 真实裂纹
    "relic_300002": """
    <g stroke="#0d0f14" stroke-linejoin="miter">
      <!-- 透明高脚杯体 -->
      <path d="M68,46 L188,46 C188,112 162,146 128,148 C94,146 68,112 68,46 Z" fill="#f5f4ef" stroke-width="5"/>
      <path d="M128,46 L186,46 C184,106 160,140 128,144 Z" fill="url(#dots)" stroke="none"/>
      <!-- 椭圆形杯口 -->
      <ellipse cx="128" cy="46" rx="60" ry="12" fill="#d8d7d0" stroke-width="4.5"/>
      <!-- 优雅细杯柄与圆底座 -->
      <rect x="121" y="148" width="14" height="62" fill="#f5f4ef" stroke-width="4.5"/>
      <ellipse cx="128" cy="216" rx="54" ry="14" fill="#d8d7d0" stroke-width="4.5"/>
      <!-- 醒目的易碎玻璃裂纹 -->
      <polyline points="146,56 132,88 144,108 124,132" fill="none" stroke="#1430ff" stroke-width="4"/>
      <line x1="132" y1="88" x2="112" y2="96" stroke="#1430ff" stroke-width="3"/>
    </g>
    """,

    # 300003 贪婪血玉 — 古董金属镶爪怀表/红宝石胸针坠饰
    "relic_300003": """
    <g stroke="#0d0f14" stroke-linejoin="miter">
      <!-- 顶部挂环 -->
      <circle cx="128" cy="34" r="14" fill="#f5f4ef" stroke-width="4.5"/>
      <!-- 复古金属雕花椭圆形戒托 -->
      <ellipse cx="128" cy="136" rx="68" ry="84" fill="#161922" stroke-width="5"/>
      <ellipse cx="128" cy="136" rx="56" ry="70" fill="#d8d7d0" stroke-width="3.5"/>
      <!-- 居中深红抛光蛋面血玉 -->
      <ellipse cx="128" cy="136" rx="42" ry="54" fill="#d12638" stroke-width="4.5"/>
      <!-- 高光切面与金属利爪扣 -->
      <path d="M104,104 C112,92 126,90 132,96" fill="none" stroke="#f5f4ef" stroke-width="5"/>
      <polygon points="84,84 106,102 96,112" fill="#f5f4ef" stroke-width="3"/>
      <polygon points="172,84 150,102 160,112" fill="#f5f4ef" stroke-width="3"/>
      <polygon points="84,188 106,170 96,160" fill="#f5f4ef" stroke-width="3"/>
      <polygon points="172,188 150,170 160,160" fill="#f5f4ef" stroke-width="3"/>
    </g>
    """,

    # 300004 招灾铜铃 — 微微倾斜的古青铜手摇祭铃 + 绳结 + 铃舌
    "relic_300004": """
    <g stroke="#0d0f14" stroke-linejoin="miter" transform="rotate(-12 128 132)">
      <!-- 顶部绳结挂环 -->
      <path d="M106,46 C106,24 150,24 150,46" fill="none" stroke-width="5"/>
      <rect x="112" y="46" width="32" height="18" fill="#d12638" stroke-width="4"/>
      <!-- 宽口古青铜钟体 -->
      <path d="M96,64 L160,64 C168,128 196,166 208,186 L48,186 C60,166 88,128 96,64 Z" fill="#b59f47" stroke-width="5"/>
      <path d="M132,64 L160,64 C168,128 196,166 208,186 L132,186 Z" fill="url(#hatch)" stroke="none"/>
      <!-- 铸造铭文腰带 -->
      <line x1="76" y1="146" x2="180" y2="146" stroke-width="4"/>
      <line x1="66" y1="162" x2="190" y2="162" stroke-width="3"/>
      <!-- 垂下铜铃舌 -->
      <ellipse cx="128" cy="186" rx="80" ry="12" fill="#161922" stroke-width="4"/>
      <circle cx="136" cy="206" r="15" fill="#d12638" stroke-width="4.5"/>
    </g>
    """,

    # 300005 青铜镇魂印 — 拓片古石碑/护壁铭文镇纸
    "relic_300005": """
    <g stroke="#0d0f14" stroke-linejoin="miter">
      <!-- 碑座 -->
      <rect x="44" y="198" width="168" height="26" fill="#161922" stroke-width="5"/>
      <!-- 穹顶古石碑实体 -->
      <path d="M70,198 L70,66 C70,38 186,38 186,66 L186,198 Z" fill="#f5f4ef" stroke-width="5"/>
      <path d="M84,186 L84,72 C84,54 172,54 172,72 L172,186 Z" fill="url(#dots_ink)" stroke-width="3.5"/>
      <!-- 竖排碑文拓片线 -->
      <line x1="106" y1="86" x2="106" y2="168" stroke="#0d0f14" stroke-width="4" stroke-dasharray="14 6 8 6"/>
      <line x1="128" y1="78" x2="128" y2="172" stroke="#147a6a" stroke-width="5" stroke-dasharray="18 6 10 6"/>
      <line x1="150" y1="86" x2="150" y2="168" stroke="#0d0f14" stroke-width="4" stroke-dasharray="12 8 10 6"/>
      <!-- 右下朱印落款 -->
      <rect x="142" y="156" width="20" height="20" fill="#147a6a" stroke-width="3"/>
    </g>
    """,

    # 300006 虚空星核 — 复古黄铜天文浑天仪/星盘（内悬纯黑蚀星！）
    "relic_300006": """
    <g stroke="#0d0f14" stroke-linejoin="miter">
      <!-- 浑天仪支架底座 -->
      <path d="M84,224 L172,224 L152,196 L104,196 Z" fill="#161922" stroke-width="4.5"/>
      <line x1="128" y1="176" x2="128" y2="202" stroke-width="6"/>
      <!-- 倾斜黄铜子午环与赤道环 -->
      <circle cx="128" cy="116" r="76" fill="none" stroke="#0d0f14" stroke-width="6"/>
      <circle cx="128" cy="116" r="66" fill="none" stroke="#b59f47" stroke-width="5"/>
      <ellipse cx="128" cy="116" rx="84" ry="26" transform="rotate(-24 128 116)" fill="none" stroke="#1430ff" stroke-width="5"/>
      <ellipse cx="128" cy="116" rx="28" ry="78" transform="rotate(18 128 116)" fill="none" stroke="#0d0f14" stroke-width="4"/>
      <!-- 轴心穿杆 -->
      <line x1="68" y1="44" x2="188" y2="188" stroke="#0d0f14" stroke-width="4"/>
      <!-- 中央悬空纯黑蚀球（禁保高危特征） -->
      <circle cx="128" cy="116" r="24" fill="#0d0f14" stroke="#f5f4ef" stroke-width="3.5"/>
    </g>
    """,

    # 300007 双生灵璧 — 一对绳结串联的古雕刻圆玉璧
    "relic_300007": """
    <g stroke="#0d0f14" stroke-linejoin="miter">
      <!-- 串联双璧的克莱因蓝编绳 -->
      <path d="M84,56 Q128,22 172,56" fill="none" stroke="#1430ff" stroke-width="5"/>
      <!-- 左侧古玉璧（冷金） -->
      <circle cx="94" cy="134" r="58" fill="#b59f47" stroke-width="5"/>
      <circle cx="94" cy="134" r="44" fill="none" stroke="#f5f4ef" stroke-width="2.5" stroke-dasharray="10 6"/>
      <circle cx="94" cy="134" r="20" fill="#f5f4ef" stroke-width="4.5"/>
      <!-- 右侧叠压玉璧（白玉版画网点） -->
      <circle cx="162" cy="144" r="58" fill="#f5f4ef" stroke-width="5"/>
      <circle cx="162" cy="144" r="44" fill="url(#dots_ink)" stroke-width="2.5"/>
      <circle cx="162" cy="144" r="20" fill="#eeede8" stroke-width="4.5"/>
    </g>
    """,

    # 300008 龙渊金印 — 博物馆级华丽古董仪式王冠/权杖钥
    "relic_300008": """
    <g stroke="#0d0f14" stroke-linejoin="miter">
      <!-- 华丽不对称仪式皇冠底座 -->
      <polygon points="40,186 216,186 204,218 52,218" fill="#161922" stroke-width="5"/>
      <polygon points="44,186 34,88 86,126 128,44 170,126 222,88 212,186" fill="#b59f47" stroke-width="5"/>
      <polygon points="128,44 170,126 222,88 212,186 128,186" fill="url(#hatch)" stroke="none"/>
      <!-- 镶嵌克莱因蓝核心宝石与顶珠 -->
      <circle cx="128" cy="44" r="11" fill="#f5f4ef" stroke-width="4"/>
      <circle cx="34" cy="88" r="9" fill="#f5f4ef" stroke-width="3.5"/>
      <circle cx="222" cy="88" r="9" fill="#f5f4ef" stroke-width="3.5"/>
      <polygon points="128,116 148,144 128,172 108,144" fill="#1430ff" stroke-width="4"/>
      <rect x="64" y="196" width="128" height="10" fill="#f5f4ef" stroke="none"/>
    </g>
    """,

    # 保险箱锁图标 — 实体复古黄铜挂锁
    "vault_lock": """
    <g stroke="#0d0f14" stroke-linejoin="miter">
      <path d="M84,116 L84,78 C84,42 172,42 172,78 L172,116" fill="none" stroke-width="18"/>
      <path d="M84,116 L84,78 C84,42 172,42 172,78 L172,116" fill="none" stroke="#f5f4ef" stroke-width="6"/>
      <rect x="52" y="112" width="152" height="110" fill="#b59f47" stroke-width="12"/>
      <circle cx="128" cy="156" r="14" fill="#0d0f14"/>
      <polygon points="120,164 136,164 142,196 114,196" fill="#0d0f14"/>
    </g>
    """,
}


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    for name, body in ICONS.items():
        (OUT_DIR / f"{name}.svg").write_text(HEADER + body + "\n</svg>\n", encoding="utf-8")
    print(f"Generated {len(ICONS)} non-AI physical editorial icons in {OUT_DIR}")


if __name__ == "__main__":
    main()
