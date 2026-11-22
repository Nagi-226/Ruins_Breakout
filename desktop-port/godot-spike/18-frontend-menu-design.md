# 18 — 前端启动界面设计（主菜单 / 关卡选择 / 存档 / 设置）

> 版本：v1.0 · 2026-11-22 · 蜂后（Mavis）
> 上游：`07-snuffers-art-design.md` §3.1 徽记使用层级 / §3.2 气象代号视觉系统、`08-post-spike-roadmap.md`、设定 `E:\EDAA\人类防线-组织框架设定文档-v0.9.md`
> 进度基线：`03-handoff-2026-11-18.md`（机主验收通过并授权 dev1→master 合入）；dev1 HEAD `171a8b6` == master
> 本轮范围（机主 2026-11-22 裁决）：**只出设计 + 冻结契约，界面实现留下一轮**
> 后续实施：机主已采纳 Codex 原型并批准原生菜单、独立图标及桌面启动。当前实现与验收以 `19-frontend-launcher-implementation.md` 为准；本文保留 MiniMax 提案历史供对照。

---

## 一、定位与范围

### 1.1 本轮交付

| # | 交付物 | 落点 |
|---|--------|------|
| 1 | 前端启动界面完整设计（本文档） | `desktop-port/godot-spike/18-frontend-menu-design.md` |
| 2 | 契约冻结：`events.gd` 前端信号组 | `godot/autoload/events.gd` |
| 3 | 契约冻结：`game_config.gd` 关卡登记表 / 威胁色标 / 档案页配色 / 设置默认值 | `godot/autoload/game_config.gd` |
| 4 | 契约冻结：`game_state.gd` 关卡进度与存档槽状态字段 | `godot/autoload/game_state.gd` |
| 5 | L1 契约断言同步 | `godot/tests/smoke_contracts.gd` |

### 1.2 下一轮（实现轮）范围

- 四个界面场景：`main_menu.tscn` / `level_select.tscn` / `save_load.tscn` / `settings.tscn`（均在 `godot/scenes/ui/`）
- `autoload/save_manager.gd` 第四个 autoload（存档读写 + 设置持久化）
- 等宽中文字体资产落地 + `assets/fonts/` 登记
- EDAA 徽记单色线稿版生成 + `assets/branding/` 登记
- `title_screen.tscn` 改造：去掉「按任意键」直通，改为进入主菜单

### 1.3 明确不在本轮范围（out of scope）

- **游戏内暂停菜单（ESC 菜单）**——机主本次只提「前端启动界面」。若后续要做，契约为同一组 `settings_changed` 信号 + 复用 `settings.tscn` 面板，届时另行开工单。
- 关卡内容制作 / 美术期资产
- 存档的云同步 / 多档案档位扩展

---

## 二、现状盘点：三处「地基缺失」

前端不是「把菜单画出来」这么简单——**菜单所依赖的三块地基在本项目里全部不存在或不可用**，这是本设计的第一约束。

### 2.1 无主菜单系统

`godot/scripts/ui/` 13 个脚本中无任何 menu / settings 类实现。`title_screen.gd` 是单键 splash：

```
title_screen.gd:65   get_tree().change_scene_to_file(MAIN_SCENE_PATH)   # 任意键 → main.tscn
```

且 `07-snuffers-art-design.md` §3.1 机主指令原文本就预设了菜单层——「标题与**菜单**叠加其上」。即：菜单是设定预期，不是新增需求。

### 2.2 无存档系统

| 现状 | 证据 |
|------|------|
| `GameState` 纯内存，无序列化 | `autoload/game_state.gd` 无任何 FileAccess |
| 全工程 `FileAccess` 仅 4 处 | 3 处是截图输出路径，1 处是 minimap 标定 JSON 读取 |
| 跨场景持久化靠**进程内静态变量** | `scene_link.gd:16-24` `static var enemy_snapshots / pickup_snapshots` |
| 退出即失 | 静态变量随进程存活，无磁盘落地 |

→ **「存档读取」不是一个 UI 需求，而是全新子系统。** 好消息是 `SceneLink` 已经跑通了「敌人快照 + 拾取物快照」的数据结构，存档可以复用同一套 Dictionary 语义。

### 2.3 无设置系统

`game_config.gd` 905 个常量里**只有 1 个 `var`**：`view_sensitivity`（L20）。其余全是 `const`，其中设置面板必然要动的：

| 常量 | 现值 | 消费方 | 设置副本消费影响面 |
|------|------|--------|------------------|
| `VOL_SFX` | 0.8 | `audio_manager.gd:49` | 仅 `_setup_buses()`，需补运行时重应用 |
| `VOL_LOOP` | 0.4 | `audio_manager.gd:50` | 同上 |
| `VOL_AMBIENT` | 0.25 | `audio_manager.gd:51` | 同上 |
| `FOV_BASE` | 75.0 | `player_controller.gd:116,692,695` + `test_conventional_rifles.gd:496` | 游戏消费方改读 `setting_fov`；脚本入口测试保留基准 const 的编译期访问 |
| `view_sensitivity` | 2.0（已是 var） | `player_controller.gd:382` | 无需改 |

实测 `FOV_BASE` 改为 `var` 会让 `tests/test_conventional_rifles.gd` 的脚本入口编译失败（`Identifier not found: GameConfig`）。因此六项基准保持 `const`，设置消费方改读 `setting_*` 运行时副本，详见 §6.2；原 `check_scripts.gd` 的常量折叠说明继续成立。

### 2.4 字体与主题现状（★ 关键约束）

| 项 | 现状 |
|---|------|
| 字体资源 | **零**。全工程仅 `addons/` 下 Jeh3no 脚手架自带一个 `Ticketing.ttf`（未启用） |
| theme 资源 | **零**。无任何 `.theme` 文件 |
| `project.godot` | 无 `[gui] theme/custom_font` 配置 |
| 中文渲染 | **实证正常**——`tmp_shots/street_full/night_south_street.png` 右下 HUD 的「弹药 / 全自动 / 榴弹 / EM-68A 霹雳」中文清晰无豆腐块。Godot 4 默认字体经系统回退补 CJK 字形 |

→ 结论：**中文字体不是阻塞项，但等宽字体是风格阻塞项。** 档案页风感的核心是等宽排版（实测档案页 CSS `--mono: Consolas, "Courier New", monospace`，全站 14 处等宽 + `letter-spacing: 1~6px`）。机主 2026-11-22 裁决：**引入开源等宽中文字体**。

---

## 三、视觉体系（机主 2026-11-22 裁决）

### 3.1 设定里存在两套独立视觉源流

**A 流 · 伪纪实档案页**（设定母本，`E:\EDAA\人类防线-组织框架-档案页.html` 实测提取）：

```css
--bg: #0a0b0d   --panel: #121418   --panel-2: #161920   --border: #272b33
--text: #d8d8d2   --text-dim: #8b909a
--red: #a32b24   --amber: #c99b3f   --green: #3f6b4f   --purple: #4d5286   --blue: #3d5a8c
--mono: Consolas, "Courier New", monospace
--sans: "Microsoft YaHei", "PingFang SC", "Noto Sans SC", sans-serif
```

结构特征：9 个 `<section>` / 33 张 `<table>`；类名体系 `hl`(219× 高亮) `dim`(77× 弱化) `panel`(60×) `kv`(27× 键值对) `sub-title`(33×) `sec-title`(9×) `idx`(9× 章节索引) `tier`(6× **威胁色标**) `emb-cell`(8× 徽记格) `patch`(8×) `metal`；标题字距极大（「地 球 防 卫 与 异 常 歼 灭 阵 线」逐字加空格）。

**B 流 · 战术 HUD**（游戏内既有）：主色青蓝 `Color(0.4, 0.95, 1.0)`，面甲框线（`visor_frame.gd`），ASCII 方块字符 `▮ ▯`，右下一体化武器面板。

### 3.2 裁决：档案页骨架 ＋ 关卡卡内嵌青蓝

机主 2026-11-22 裁决「档案页骨架＋关卡卡内嵌青蓝」。具体分工：

| 界面 | 体系统一 | 理由 |
|------|---------|------|
| 启动层（标题） | 档案页 | 徽记特写缓显、纯黑底、格言三词可读——`07 §3.1` 机主指令原文 |
| 主菜单 | 档案页 | 「EDAA 终端」本质是档案系统；菜单项即档案条目行 |
| 关卡选择 | 档案页骨架 ＋ **卡内嵌青蓝战术预览** | 外框是档案卡（编号 / 密级 / 键值表），内嵌预览区用青蓝线框 + 小地图底图，直接复用游戏内语言 |
| 存档读取 | 档案页 | 存档＝归档柜，槽位是档案条目 |
| 设置 | 档案页 | 表单即档案参数表 |

统一手段：**一套档案页版式（等宽字体 / 章节索引 / 密级角标 / 键值表）套所有界面**，只有关卡卡的预览区切青蓝。这样既保住档案感，又不浪费已有的 HUD 语言资产与三张 minimap 底图。

### 3.3 档案页配色 → 契约常量

档案页 CSS 变量与威胁六级色标（设定 v0.9.2：灰/绿/蓝/紫/金/红）**直接照搬为 `game_config.gd` 常量**，零转译损耗。见 §六。

---

## 四、界面结构与逐屏设计

### 4.1 层级

```
TitleScreen (scenes/ui/title_screen.tscn)      启动层：徽记缓显 → 进入主菜单
  └─ MainMenu (scenes/ui/main_menu.tscn)        主菜单
       ├─ NewGame      → 直接进 c1m1（新档）
       ├─ Continue     → SaveLoad 读档（无存档时置灰）
       ├─ Brief        → LevelSelect 关卡选择
       ├─ Settings     → Settings 设置面板
       └─ Credits      → 现有制作名单面板（沿用 title_screen 里的 CreditsPanel）
```

四级界面全部为 `CanvasLayer` 内的 `Control`，共用同一套 `.theme`（下一轮新建 `assets/ui/theme/archive_menu.tres`）。

### 4.2 启动层 TitleScreen（改造现有）

保留 `07 §3.1` 机主指令的全部现有行为：

- 纯黑底 + EDAA 徽记居中缓显（特写 ×1.9 → 拉远，3.2s，透明度 0→1）
- 标题「熄 烛 者　S N U F F E R S」与提示语淡入
- 徽记图样唯一基准 `res://assets/branding/edaa_emblem.png`（机主原创，禁止变体重绘）

**唯一改动**：`title_screen.gd:53-65` 的「任意键 → `change_scene_to_file(main.tscn)`」改为「任意键 → `change_scene_to_file(main_menu.tscn)`」。`main.tscn`（灰盒 arena）继续保留为独立可玩场景，不再是启动入口。

### 4.3 主菜单 MainMenu

```
┌──────────────────────────────────────────────────────────────────────┐
│  ▌ EDAA  地球防卫与异常歼灭阵线                        黑档·仅限司令官级阅 │
│                                                                      │
│   ╔══════════════════════════════════════════╗   ┌──────────────────┐ │
│   ║ 熄 烛 者                                  ║   │ ▸ 灯塔 ASI       │ │
│   ║ S N U F F E R S                          ║   │   信号   ● 已连通 │ │
│   ║ 熄烛者特遣队 · 雷暴                      ║   │ ─────────────── │ │
│   ║                                          ║   │ 上次作业         │ │
│   ║  ▸ 新  作  业        NEW OPERATION      ║   │ c1m1 城中村南段  │ │
│   ║  ▸ 继续作业          CONTINUE      [1]   ║   │ 蓝级 · 02:41:07  │ │
│   ║  ▸ 作战简报          OPERATION BRIEF     ║   │ ─────────────── │ │
│   ║  ▸ 设  置            SETTINGS            ║   │ 存档槽           │ │
│   ║  ▸ 制作名单          CREDITS             ║   │ auto    c1m1     │ │
│   ║                                          ║   │ manual_1  空     │ │
│   ╚══════════════════════════════════════════╝   └──────────────────┘ │
│                                                                      │
│  IDENTIFY · ERADICATE · SILENCE        build 2026.11.22 · dev1        │
└──────────────────────────────────────────────────────────────────────┘
```

- **左区（62%）**：徽记**单色线稿版**水印，极低透明度（8–12%），叠极缓慢扫描线噪点；主菜单项为**档案条目行**而非按钮方框——左端 `▸` 指示器、等宽大写英文副标、选中时该行左侧出现 2px 琥珀竖条 + 整行底色微亮
- **右区（38%）**：「灯塔」状态面板（伪终端）。`灯塔` = 设定 v0.4 起的战略 AGI，是 EDAA 的情报中枢，用作菜单右侧的实时信息面板在设定上自洽
- **底部**：档案页同款格言三词（随徽记拉远依次可读）+ 构建版本串
- **「继续作业」**：无存档时置灰并显示 `NO RECORD`；有存档时右侧显示最近槽位摘要
- 键盘：`W/S` 或 `↑/↓` 移动，`Enter` 确认，`Esc` 返回上一级；鼠标可点

### 4.4 关卡选择 LevelSelect（作战简报）

左栏＝档案卡列表，右栏＝选中卡的战术预览。

```
┌────────────────────────────┬──────────────────────────────────────────┐
│ ▣ c1m1  城中村南段          │  ╭─ 战术预览 ───────────────────────╮ │
│   OLD TOWN SOUTH            │  │   [青蓝线框 + 离线俯视底图]      │ │
│   威胁定级 [■蓝]  响应 三级 │  │        ▽ 玩家标记                │ │
│   状态 已完成                │  ╰──────────────────────────────────╯ │
├────────────────────────────┤   区域   城中村南段主街 / T 字横街      │
│ ▣ c1m2  仓库区              │   面积   460 × 320 m                  │
│   DISTRICT B                │   驻军   人类寄生体 30 · 孢子 24       │
│   威胁定级 [■紫]  响应 二级 │           二次变异体 10                 │
│   状态 已解锁                │   要素   JB-02 装备领取 · 夜视        │
├────────────────────────────┤   通关   抵达撤离点并登机             │
│ ▤ 靶场   综合武器靶场        │                                          │
│   （非正式 · 全武器解锁）    │   [ 部署 ]        [ 读取存档 ]        │
└────────────────────────────┴──────────────────────────────────────────┘
```

**关卡登记表**（`GameConfig.LEVEL_REGISTRY`，见 §六）字段：

| 字段 | 说明 |
|------|------|
| `code` | 显示编号（`c1m1` / `c1m2` / `RANGE`） |
| `name_cn` / `name_en` | 中文地名 / 英文代号 |
| `scene_path` | 实际场景路径 |
| `threat_tier` | 威胁定级 `&"gray"/&"green"/&"blue"/&"purple"/&"amber"/&"red"` |
| `response_level` | 响应等级 `&"one".."four"`（设定四级制） |
| `order_index` | 排序 |
| `is_official` | `false` = 靶场等非正式场景 |
| `preview_map` / `preview_calib` | 缩略图底图与标定 JSON |
| `brief` | 简报文本 |

**关键资产复用（零新增成本）**：项目已有三张离线渲染的俯视底图 + 标定 JSON，直接当关卡缩略图：

| 关卡 | 底图 | 大小 |
|------|------|------|
| c1m1 城中村南段 | `assets/ui/minimap_street.png/.json` | 1.44 MB |
| c1m2 仓库区 | `assets/ui/minimap_district_b.png/.json` | 3.09 MB |
| 靶场 | `assets/ui/minimap_range.png/.json` | 80 KB |

缩略图渲染用现成的 `assets/ui/minimap_mask.gdshader`（圆形遮罩）——关卡卡内用**矩形框 + 网格刻度**版本，HUD 小地图继续用圆形，两者共用同一 shader 资产。

**★ 关卡编号与实际场景已分叉，需显式登记**：设定文档 12 的编号表写 `c1m2_oldtown_metro`（地铁口街区），但实际第二关工程实现是**仓库区**（`district_b.tscn`，460×320m 庭院 + 巨型仓库 + JB-02 装备区）。`03-handoff-2026-10-25.md` 起已按 `district_b` 施工。登记表以**工程实际**为准（`c1m2` = 仓库区），编号名保留 `c1m2` 以维持序列连续；若机主后续要把叙事名改回「地铁口街区」，只需改登记表 `name_cn`，不动场景。

**解锁规则**：c1m1 与靶场初始解锁；完成 c1m1 后解锁 c1m2。当前 `street_builder.gd` 的门 B 直接进入仓库区，钥匙在同图 E5 车库后院；`alley_next` 保留作技术储备，不进登记表。

**★ 直接进入 c1m2 的语义**：当前正常流程是 c1m1 本图后院取钥匙 → 门 B → c1m2。关卡选择里直接「部署 c1m2」时，`GameState` 重置为该关起始态（武器解锁状态由 c1m2 的 builder 自行规定），**不继承 c1m1 的进度**。当前由 `FrontendManager.start_operation()` 复用 `GameState.reset()` 并清理 SceneLink 快照，见 19 实施文档。

### 4.5 存档读取 SaveLoad

存档模型（见 §五）：**每关卡一个自动槽 ＋ 3 个通用手动槽**。

```
┌─ 归档柜 ARCHIVE ────────────────────────────────────────────┐
│  ▸ AUTO     c1m1 城中村南段      蓝级   11-18 21:04   14.2MB │
│  ▸ SLOT 1   c1m2 仓库区          紫级   11-20 09:31    —    │
│  ▸ SLOT 2   —                     —      —            空    │
│  ▸ SLOT 3   —                     —      —            空    │
│                                                    [ 读取 ] │
└──────────────────────────────────────────────────────────────┘
```

- 自动槽不显示「删除」按钮（由系统管理），手动槽可删除
- 槽位行显示：关卡代号 + 威胁色标 + 存档时间戳 + 游玩时长 + 击杀数 + 已拾取要素数
- 「读取」→ `save_loaded` 广播 → 恢复 `GameState` 全量 + 关卡进度 → `change_scene_to_file(level.scene_path)`
- 覆盖写入前二次确认（档案页风的确认条，非模态弹窗）

### 4.6 设置 Settings

档案页参数表形态，左标签右控件，中间点线引导（同 `--mono` + `letter-spacing`）。

| 组 | 项 | 默认 | 范围/类型 | 落点 |
|----|----|------|----------|------|
| 控制 | 鼠标灵敏度 | 2.0 | 0.3–5.0 | `GameConfig.view_sensitivity`（既有 var） |
| 控制 | 开镜灵敏度倍率 | 0.3 | 0.1–1.0 | `GameConfig.setting_ads_sensitivity`（新 var，默认 = `AIM_SENS_FACTOR`） |
| 控制 | 反转 Y 轴 | false | bool | `GameConfig.setting_invert_y`（新 var） |
| 视图 | 基准 FOV | 75.0 | 60–100 | `GameConfig.setting_fov`（新 var，默认 = `FOV_BASE`） |
| 视图 | 显示小地图 | true | bool | `GameConfig.setting_show_minimap`（新 var） |
| 视图 | 伤害数字 | true | bool | `GameConfig.setting_show_damage_numbers`（新 var） |
| 音频 | 主音量 | 1.0 | 0–1 | `GameConfig.setting_vol_master`（新 var） |
| 音频 | 音效组 | 0.8 | 0–1 | `GameConfig.setting_vol_sfx`（新 var，默认 = `VOL_SFX`） |
| 音频 | 循环组 | 0.4 | 0–1 | `GameConfig.setting_vol_loop`（新 var，默认 = `VOL_LOOP`） |
| 音频 | 环境组 | 0.25 | 0–1 | `GameConfig.setting_vol_ambient`（新 var，默认 = `VOL_AMBIENT`） |
| 音频 | 音高抖动 | 0.1 | 0–0.3 | `GameConfig.setting_sfx_pitch_jitter`（新 var，默认 = `SFX_PITCH_JITTER`） |

设置**实时生效**（改滑条立刻听到／看到变化），并持久化到 `user://settings.json`（下一轮由 `SaveManager` 负责落地）。

> ★ 音频三总线现状：`audio_manager._setup_buses()` 只在 `_ready` 调一次 `_ensure_bus()`。要让音量滑条实时生效，下一轮需给 `audio_manager` 加一个公开的 `apply_bus_volumes()`，由 `settings_changed` 信号驱动调用。**本轮只冻结契约，不改实现。**
>
> ★ 基准常量与玩家副本分离的原因见 §6.2：`GameConfig` 的 `const` 承担 §7 对照表的验收基准语义，且 `tests/` 下的 `-s` 模式入口脚本直接引用它们（`const` 才能编译期解析）。因此**不把基准常量改成 `var`**，而是新增 `setting_*` 副本，让消费方下一轮改读副本。

---

## 五、存档模型（下一轮实现，本轮只冻结契约）

### 5.1 槽位模型

| 槽位 | id | 规则 |
|------|-----|------|
| 自动槽 | `auto` | **每关卡一个**（键 = `auto_<level_id>`），关键节点自动写；不显示删除 |
| 手动槽 | `manual_0` … `manual_2` | 玩家可命名、可覆盖、可删除 |

### 5.2 存储

| 项 | 值 |
|---|---|
| 目录 | `user://saves/` |
| 文件 | `user://saves/<slot_id>.json` |
| 格式 | JSON（项目已有 `JSON.parse_string` 使用先例：minimap 标定） |
| 版本 | `GameConfig.SAVE_FORMAT_VERSION = 1` |
| 设置 | `user://settings.json`（与存档分离） |

### 5.3 存档内容

```
{
  "version": 1,
  "slot_id": "auto_c1m1",
  "level_id": "c1m1",
  "saved_at": "2026-11-18T21:04:33",
  "playtime_sec": 942,
  "state": { ...GameState 全量字段... },
  "level_progress": {
     "levels_unlocked": {...}, "levels_completed": {...},
     "mission_points": {...},
     "enemy_snapshots": {...},   # 复用 SceneLink 的 Dictionary 语义
     "pickup_snapshots": {...}
  }
}
```

`enemy_snapshots` / `pickup_snapshots` 直接沿用 `scene_link.gd` 已跑通的 `Dictionary` 结构（`scene_path → Array[{name,pos,health}]` / `Array[String]`），避免两套语义。

### 5.4 恢复流程

```
读档 → SaveManager 解析 JSON → 校验 version 与 level_id 有效性
     → 写回 GameState 全量字段 + 关卡进度字段
     → 广播 save_loaded
     → change_scene_to_file(LEVEL_REGISTRY[level_id].scene_path)
     → 场景侧（下一轮）按 enemy_snapshots / pickup_snapshots 恢复跨场景实体
```

---

## 六、契约冻结（2026-11-22 蜂后冻结）

### 6.1 `autoload/events.gd` — 新增前端信号组

命名遵循现有约定（过去式表事件、现在/进行式表状态广播）：

```gdscript
# ===== 前端菜单 / 关卡 / 存档 / 设置 =====
## 菜单屏幕切换。screen: &"title" / &"main_menu" / &"level_select" / &"save_load" / &"settings" / &"credits"
signal menu_screen_changed(screen: StringName)
## 选中关卡并确认部署（关卡选择界面广播，随后由主菜单切场景）
signal level_selected(level_id: StringName)
## 关卡解锁（完成一关后解锁下一关；关卡选择界面刷新用）
signal level_unlocked(level_id: StringName)
## 存档写入完成。slot_id: &"auto_<level_id>" 或 &"manual_0..2"
signal save_written(slot_id: StringName)
## 存档读取完成
signal save_loaded(slot_id: StringName)
## 存档删除
signal save_deleted(slot_id: StringName)
## 设置项变更（实时生效的驱动信号）。key 见 GameConfig.SETTING_KEYS；value 为 float/bool/StringName
signal settings_changed(key: StringName, value: Variant)
```

共 **7 个新信号**（现有 55 → 62）。

### 6.2 `autoload/game_config.gd` — 新增常量组

| 组 | 常量 | 说明 |
|----|------|------|
| 关卡登记表 | `LEVEL_REGISTRY` | `Dictionary`，`level_id → 关卡元数据`（字段见 §4.4） |
| 威胁色标 | `THREAT_TIER_COLORS` | 六级色标，直接取自档案页 CSS（设定 v0.9.2 六色） |
| 档案页配色 | `UI_ARCHIVE_BG` / `_PANEL` / `_PANEL2` / `_BORDER` / `_TEXT` / `_TEXT_DIM` / `_ACCENT` | 档案页 CSS 变量直译 |
| HUD 青蓝 | `UI_HUD_CYAN` | `Color(0.4, 0.95, 1.0)`，与 `visor_frame.gd` / `hud.gd` 既有主色一致 |
| 存档 | `SAVE_DIR` / `SAVE_SLOT_COUNT` / `SAVE_AUTO_SLOT_ID` / `SAVE_FORMAT_VERSION` / `SETTINGS_PATH` | 存储约定 |
| 设置键名 | `SETTING_KEYS` | `Array[StringName]`，设置项 id 白名单（灵敏度/FOV/音量/开关） |
| 设置默认值 | `SETTING_*_DEFAULT` 系列 | 每个可调项的默认值（`view_sensitivity` 已有 var，不重复定义） |

**★ 架构约定（已按实证修订）：契约基准常量一律保持 `const` 不动，玩家可调值另存同名 `setting_*` 运行时副本。**

原方案是「把六个基准常量 `const→var`」，实施中被**实证推翻**：

| 实测 | 结果 |
|------|------|
| `FOV_BASE` 为 `const` → 跑 `test_conventional_rifles.gd` | `CONVENTIONAL_RIFLES assertions=325 failures=0` |
| `FOV_BASE` 改为 `var` → 同一命令 | `SCRIPT ERROR: Compile Error: Identifier not found: GameConfig` |

根因即 `godot/tools/README.md` 坑 #5：「`--check-only --script` 在 headless 下无法解析 autoload 成员访问（`Events.*` 信号、`GameConfig.<var>`、`GameState.*` 一律误报 `Identifier not found`；**常量访问不受影响**）」。`tests/test_conventional_rifles.gd:496` 在 `-s` 模式入口脚本里直接引用 `GameConfig.FOV_BASE`，`const` 可编译期解析，改 `var` 即编译失败。

→ 修订方案：**基准常量全部不动**（它们承担 §7 对照表的验收基准语义，本就不该被玩家设置改动），另加一组运行时可调副本：

| 基准常量（保持 const） | 玩家可调副本（新增 var） | 下一轮消费方 |
|------------------------|--------------------------|-------------|
| `FOV_BASE` 75.0 | `setting_fov` | `player_controller.gd:116/692/695` |
| `AIM_SENS_FACTOR` 0.3 | `setting_ads_sensitivity` | `player_controller.gd:384` |
| `VOL_SFX` 0.8 | `setting_vol_sfx` | `audio_manager.gd:49` |
| `VOL_LOOP` 0.4 | `setting_vol_loop` | `audio_manager.gd:50` |
| `VOL_AMBIENT` 0.25 | `setting_vol_ambient` | `audio_manager.gd:51` |
| `SFX_PITCH_JITTER` 0.1 | `setting_sfx_pitch_jitter` | `audio_manager.gd:70/78` |
| —（新增） | `setting_vol_master` 1.0 | 总控乘算 |
| —（新增） | `setting_invert_y` false | `player_controller.gd` 视角 |
| —（新增） | `setting_show_minimap` true | `hud.gd` / `minimap.gd` |
| —（新增） | `setting_show_damage_numbers` true | `hud.gd` 伤害飘字 |

副本默认值 = 对应基准常量（L1 断言逐项锁定「副本 == 基准」）。

> `view_sensitivity` 本就是 `var`（既有先例），保持原名不动以免破坏 `player_controller.gd:382` 的引用；`SETTING_KEYS` 的 `&"sensitivity"` 映射到它。

**本轮对既有常量的净改动 = 0**（只增注释），既有代码零回归。

### 6.3 `autoload/game_state.gd` — 新增状态字段

```gdscript
## 当前关卡 id（关卡选择界面写入；&"" = 未选）
var current_level: StringName = &""
## 已解锁关卡 id 集合（level_id → true）
var levels_unlocked: Dictionary = {}
## 已完成关卡 id 集合（level_id → true）
var levels_completed: Dictionary = {}
```

**`reset()` 语义（已落地）**：只把 `current_level` 置 `&""`，并调用 `_ensure_initial_levels()` **补齐** `GameConfig.LEVELS_INITIAL_UNLOCKED`（c1m1 + 靶场）——**只增不删**。

理由：`reset()` 的实际调用方是 `mission_end_screen.gd:72/78`（重开本关 / 返回标题）。若 `reset()` 清空进度，会踩「打赢 c1m1 → 重开本关 → 完成记录被清 → c1m2 又锁回去」的自伤路径。故关卡进度跨任务重开保留，**仅「新游戏」流程由前端显式清空**（下一轮的 `SaveManager` / 主菜单负责）。

L1 断言已覆盖该语义：`reset()` 后 `levels_unlocked.size() == 2`（仅 c1m1 + 靶场）；模拟「完成 c1m1 并解锁 c1m2」后再 `reset()`，两条记录仍保留。

### 6.4 第四个 autoload：`SaveManager`（下一轮落地）

**本轮只在本文档冻结规格，不创建文件、不改 `project.godot`。**

理由：`GameState` 自述「纯数据容器……业务逻辑禁止进本文件」；存档 = 序列化 + 磁盘 IO ＝ 业务逻辑，塞进 `GameState` 违反其自述约束。独立 autoload 是干净解。

规格要点：

| 项 | 值 |
|---|---|
| 路径 | `godot/autoload/save_manager.gd` |
| 注册 | `project.godot` `[autoload]` 追加 `SaveManager="*res://autoload/save_manager.gd"`（顺序在 GameState 之后） |
| 职责 | 存档槽读写删、设置持久化、存档摘要查询、写入前校验 |
| 禁止 | 不得绕过 `GameState` 直接改业务状态（必须走 `GameState` 字段 + `Events` 广播） |

---

## 七、视觉资产需求（下一轮）

| # | 资产 | 来源 | 许可 / 登记 | 工艺约束 |
|---|------|------|------------|---------|
| 1 | **等宽中文字体** | 推荐 **Sarasa Mono SC**（更纱黑体，OFL-1.1，CJK 真等宽，ASCII 与 CJK 严格 1:2 对齐）；备选 Maple Mono NF CN（OFL-1.1，体积更小） | OFL-1.1 → 登记 `godot/ATTRIBUTION.md` | ★ **必须 `fonttools pyftsubset` 子集化**到工程实际用字（预计 1–3 MB），全量包体不可接受 |
| 2 | **EDAA 徽记单色线稿版** | 由 `godot/assets/branding/edaa_emblem.png` 用 Pillow 确定性生成（去色 → 阈值提线 → 单色描边） | 机主原创资产衍生品 | ★ 沿用 `07 §3.3`「**不让 AI 画徽记**」铁律；禁止变体重绘；线稿版仅用于 UI 水印与档案卡 |
| 3 | **气象符号章** | 雷暴＝积雨云+折线闪电；浓雾＝三条波浪横线 | 随 `07 §3.2` | 可用 Pillow 矢量绘制，无需 AI 出图 |
| 4 | **威胁六级色标** | 直接用 `THREAT_TIER_COLORS` | 零资产 | 纯色块，无需图片 |
| 5 | **关卡缩略图** | 复用现有三张 minimap 底图 | 零新增资产 | 配合 `minimap_mask.gdshader` |

---

## 八、派单切分（下一轮）

按 `AGENTS.md` 团队边界表：

| Agent | 域 | 任务 | 独占写入 |
|-------|----|------|---------|
| **W5 颜面蜂** | ui | 四个界面场景 + 主题 `.theme` + 档案页版式组件 | `scenes/ui/`、`scripts/ui/`、`assets/ui/` |
| **W6 质检蜂** | 质量 | `SaveManager` 的 L1 断言、headless 存档往返测试、四场景冒烟纳入 `check.ps1` 步骤 e | `tests/`、`tools/`、`export_presets.cfg` |
| **O 蜂后（我）** | 架构 | `SaveManager` autoload 落地 + `project.godot` 注册 + 视觉资产（字体子集化 / 徽记线稿 / 气象符号） | `autoload/`、`project.godot`、`assets/fonts/`、`assets/branding/` |

共享文件（`project.godot` / autoload 三件套 / `export_presets.cfg`）**只由蜂后或 W6 串行修改**。

### 验收口径

| 门禁 | 判据 |
|------|------|
| L1 | `check.ps1` 全绿（脚本编译 / 契约断言 / 四新场景冒烟 / 场景节点断言） |
| L2 契约 | `smoke_contracts.gd` 新增断言：`LEVEL_REGISTRY` 三条目字段完整、六级色标齐全、7 个新信号存在、存档路径常量正确、const→var 项默认值不变 |
| 视觉 | 1920×1080 实拍四屏截图；中文字体无豆腐块；等宽排版对齐；关卡卡缩略图取自 minimap 底图 |
| 交互 | 键鼠双通道；`Esc` 逐级返回；存档往返后 `GameState` 字段完全一致（headless 断言） |

---

## 九、风险与未验证项

| # | 项 | 说明 |
|---|------|------|
| 1 | **等宽字体子集化后的缺字风险** | 若子集化漏字，界面出现豆腐块。判据：子集化后必须跑一遍「界面所有中文字符都在子集内」的断言 |
| 2 | ★ **基准常量不可改 `var`**（已实证修订） | 原方案要 `FOV_BASE` 等六项 `const→var`。实测：`FOV_BASE` 一旦改成 `var`，`tests/test_conventional_rifles.gd` 在 `-s` 模式直接编译失败（`Identifier not found: GameConfig`），对照实验 `const` 时 325 断言全过。根因见 `tools/README.md` 坑 #5。**修订为：基准常量保持 `const` 不动，新增 `setting_*` 运行时副本**，消费方下一轮改读副本 |
| 3 | **存档与 SceneLink 静态快照的耦合** | `SceneLink` 的静态字典是**进程内**的；存档要落地必须把它序列化进存档文件。语义已统一，但**跨进程恢复**（退出游戏再读档）的敌人归位逻辑尚未验证——下一轮必须有一条「退出→重启→读档→敌人归位」的真实链路断言 |
| 4 | **关卡编号叙事名分叉** | 登记表以工程实际（c1m2＝仓库区）为准；若机主要改叙事名，只需改 `name_cn` |
| 5 | **游戏内暂停菜单未做** | 本轮明确 out of scope。契约已备好（复用 `settings_changed`），后续开工单即可 |
| 6 | ★ **观察到的既有疑似缺陷（非本轮范围，建议单独派单）** | `tmp_shots/street_full/night_south_street.png` 街景中央有一块**游离的黑色立面板块**（约 100×125 px，带稀疏窗光），悬在路面上方遮住天际线。已用 4 张同场景截图同屏区对比排除 HUD 固定元素（小地图是右上角圆形 Control，且该图无小地图），判定为**世界空间 3D 物体**——`street_builder` 疑似生成了游离立面。另 `tmp_shots/street_spores/night_spore_north.png` 夜景立面有条纹状异常 |

---

*本文档 v1.0。视觉体系、字体方案、本轮范围三项由机主 2026-11-22 裁决。所有设定为虚构创作。*
