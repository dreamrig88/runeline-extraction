# 资产交接契约：`visual_asset_v1`（冻结版）

> 状态：**2026-12-23 冻结生效** · 生产方：**Codex**（`assets/fortress/`、`assets/modules/`、`tools/art_bake/`） · 消费方：**Antigravity**（`ui/`、`scenes/`、`assets/ASSET_MANIFEST.json`）

## 1. 制作铁律：运用本机军火库，禁用纯代码替代美术成品

制作人明确指令：**「记住要运用好本机上的军火库，不要代码解决一切」**。所有最终交付资产须由本机真实生产管线输出，并在 `provenance.json` 中记录工具与版本：

- **Blender 5.3（Cycles / RTX 5060 OptiX）**：真三维建模、分件、倒角、雕刻、材质贴图烘培与统一样式渲染；
- **ComfyUI / 4x-AnimeSharp**：材质贴图增强、表面肌理或概念细化（严禁生成新角色原画覆盖 4 张锁定原画）；
- **After Effects 24.2.1**：仅用于复杂非刚体动效短序列（弓弦崩弹、能量流束、蒸汽泄压、金砂沸腾与结晶）；
- **psd-tools / 分层源文件**：维护分层贴图与对位底板；
- **StudioKit（P0 / GoldSand / BigSoundBank）**：实拍纹理与实录声效（原件严禁独立入库或外发）；
- **Godot 4.7.2**：仅负责实时着色（R/G/B 掩膜）、刚体旋转/后坐/呼吸、三拍通电状态机、右格→左炮联动与交互响应。

## 2. 美术与光学规范（「深渊标本箱」微缩文物）

- **风格定位**：**A（古典精密机械：黄铜、齿轮、绞盘、仪表）+ B（深渊神秘学：鲸骨、悬浮晶体、星盘、铭文、金砂）**，并以 **C（巨构混凝土、模块化装甲、克莱因蓝能源管）** 为城防建筑骨架；左侧城墙重塑为**搭建在巨鲸遗骸之上的深渊移动要塞**。
- **材质压饱和配方**：鲸骨走冷象牙灰，混凝土/黑曜石走炭灰，做旧哑光黄铜仅用于齿轮/铰链/表盘（严禁大面积暖黄泛土豪金）；高纯度锚点仅留给 **`#0E2EFF` 克莱因蓝**（供能/导流）与瞬态 **`8%–15%` 鎏金**（精炼/稀有/激活触发）。
- **统一打光**：**左上 45° 冷白主光** + **右下微弱青蓝冷补光** + **独立接触阴影/AO 底影层**，与现行 `bg_corridor/bg_furnace/bg_vault.png` 版画方向一致。
- **相机与安全框**：
  - 右盘模块：正交或极小畸变长焦斜俯视，**俯角 `32°–38°`、偏航 `15°–20°`**；实体本体占单格画布 **`72%–78%`**，四周留足蓝图连线、`断电`/`保险锁` 与 `1 拿起/2 换位` 呼吸区。
  - 左墙要塞与三炮位：正侧微透视，与右侧 `3×3` / `8×6` 蓝线端头自然对齐；保留仓库现有 **6 行映射 3 个实体炮位** 机制。
- **右盘底格**：保持**冷白档案纸底**；**奇物（8 件）排入第二批**（博物馆藏品式布光）。

## 3. R/G/B 三通道辅助掩膜协议（`mask_channels`）

每件资产随主图附一张同尺寸线性无压缩掩膜贴图（`*_mask.png`），RGB 语义锁死：

- **R 通道**：克莱因蓝能量区（管道、晶核、晶体棱面）— Godot 驱动从连接口扫光充能；
- **G 通道**：金属/受热区（炮闩、散热片、表盘）— Godot 驱动开火冷光与过载暗红发热；
- **B 通道**：鎏金/精炼区（星盘铭文、稀有边饰）— Godot 驱动平时内敛、高光/精炼瞬态流金。
- 独立 **接触阴影/AO 贴图**（`*_shadow.png`，可选但强烈推荐），用于将微缩模型自然压进纸面与版画地面。

## 4. 坐标、状态词典与 JSON 结构

- **坐标约定**：**未裁切画布左上角 `(0, 0)` 为原点，像素单位，`+X` 向右，`+Y` 向下**。
- **炮台挂点**：`pivot`（旋转轴）、`muzzle`（炮口发射点）、`mount`（底座锚点）必须独立；后坐沿 `recoil_axis` 执行，炮口须随炮身联动。
- **五态词典**：`dormant`（沉睡）、`powered`（通电）、`active`（运行）、`fire`（开火）、`recover`（复位/散热）。按模块声明实际支持状态；凡能由 Godot 实时驱动的旋转/后坐/呼吸/扫光绝不烘焙成序列帧。

### JSON 示例（单件交付放置于 `assets/modules/<asset_id>.json` 或 `assets/fortress/<asset_id>.json`）

```json
{
  "schema_version": "visual_asset_v1",
  "asset_id": "mod_200201_ballista",
  "module_id": 200201,
  "variant": "default",
  "asset_version": "1.0.0",
  "canvas_size": [512, 512],
  "reference_size": [512, 512],
  "trim_rect": [0, 0, 512, 512],
  "atlas_rect": [0, 0, 512, 512],
  "pivot": [256, 256],
  "facing": [1.0, 0.0],
  "rotation_limit": [-0.46, 0.46],
  "recoil_axis": [-1.0, 0.0],
  "sockets": {
    "mount": [256, 280],
    "pivot": [256, 256],
    "muzzle": [448, 256]
  },
  "parts": [
    { "id": "base", "parent": "", "z_index": 0, "motion": "static" },
    { "id": "bow", "parent": "base", "z_index": 1, "motion": "aim_recoil" }
  ],
  "textures": {
    "albedo": "res://assets/modules/mod_200201_ballista.png",
    "mask": "res://assets/modules/mod_200201_ballista_mask.png",
    "shadow": "res://assets/modules/mod_200201_ballista_shadow.png"
  },
  "mask_channels": {
    "r": "klein_energy",
    "g": "metal_heat",
    "b": "gilded_refine"
  },
  "alpha_mode": "straight",
  "color_space": "srgb",
  "states": ["dormant", "powered", "active", "fire", "recover"],
  "fps": 30,
  "frame_count": 1,
  "loop": true,
  "event_frames": {},
  "path": "assets/modules/mod_200201_ballista.png",
  "sha256": "<64-hex>"
}
```

## 5. 首批试点清单与体积预算

| 资产 ID | 对应物 | 尺寸上限 | 关键要求 |
| :--- | :--- | :--- | :--- |
| `fortress_whalebone_v1` | 巨鲸遗骸要塞城墙一段 | `1024×1024` | 独立 `mount_0`、`mount_1`、`mount_2` 与 `exhaust_valve`（过载排气阀）挂点 |
| `mod_200201_ballista` | 裂空弩炮（**首个串行完整样件**） | `512×512` | 鲸骨弓臂 + 机械绞盘 + 贯穿式箭轨；同时覆盖右盘缩略微缩件与左炮分件（`variant: "turret"` 或独立 `turret_200201_ballista`） |
| `mod_200001_furnace` | 灵石炉 | `512×512` | 底座 + 悬浮核 + 三层约束环分件（由 Godot 实时反转与呼吸） |
| `mod_200101_prism` | 聚灵棱镜 | `512×512` | 精密黄铜支架 + 切割水晶（由 Godot 实时偏转与折射光） |

**全量预算护栏**：首批试点总新增体积目标 ≤ `4 MB`；后续全部 16 模块 + 8 奇物 + 城墙上线后，`build/web/index.pck` 尽量控制在合理增量（实时驱动优先于大序列帧）。

## 6. 合流与登记规则

- Codex 交付成品至 `assets/fortress/`、`assets/modules/` 并随附 `provenance.json` / 每件 `visual_asset_v1` JSON（含真实 SHA-256），**不直接写 `assets/ASSET_MANIFEST.json`**；
- Antigravity 复核规格后统一写入 `assets/ASSET_MANIFEST.json`、生成/提交 `.import` 与 `.uid`，并完成 Godot 实时整合、冒烟测试与 Windows / WebGL2 验收。
