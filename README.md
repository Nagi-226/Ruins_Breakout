# 《熄烛者》Snuffers

<img src="godot/assets/branding/snuffers_icon.png" width="96" align="right" alt="Snuffers 独立启动图标">

基于 EDAA 原创世界观的第一人称战术射击游戏，以熄烛者特遣队执行异常应对任务为主题。当前主线使用 **Godot 4.6.2 标准版 + GDScript**。

> **当前验收状态 · 2026-11-22**：机主已通过启动终端、独立图标、真实加载界面与游戏内暂停菜单验收，批准 `dev1 → master` 合入。对应玩法提交为 `20cbeeb`，完整记录见[当天交接](desktop-port/godot-spike/03-handoff-2026-11-22.md)。

## 当前可玩内容

- **原生行动终端**：开始作业、关卡简报、11 项实时设置、资产署名与退出确认；桌面和窗口使用项目原创的独立启动图标。
- **真实加载界面**：开始作业后显示雷暴背景和资源加载进度；场景初始化完成并绘制满条后切入游戏。
- **游戏内暂停**：`Esc` 打开居中的继续／设置／返回主菜单／退出选项；暂停冻结游戏、换弹及蓄力输入，返回与退出需确认。
- **战术射击**：雷械与 SIG516、SR25、M700 等现役武器，包含独立枪声、光学准星、变倍瞄具、武器配件和实装换弹动作；纳米装甲、隐形、夜视与战术地图已接入。

| 区域 | 当前用途 |
|---|---|
| C1M1 · 城中村南段 | 首个正式关卡，主街、巷弄与取证目标 |
| C1M2 · 仓库区 | 第二个正式关卡，工业货区、仓库与装甲车领装；完成 C1M1 后解锁 |
| 综合武器靶场 | 全武器解锁的校准场，不计入正式任务进度 |

**进度记录**：设置以及正式关卡完成／解锁记录可跨启动保留。新作业会重置关卡记录；完整任务快照尚未接入，当前“继续作业”为禁用状态。

### 原生界面

![Godot 原生行动终端](desktop-port/godot-spike/screenshots/main_menu_2026_11_22.png)

<details>
<summary>查看加载与暂停界面</summary>

![真实加载界面](desktop-port/godot-spike/screenshots/loading_screen_2026_11_22.png)

![游戏内居中暂停菜单](desktop-port/godot-spike/screenshots/pause_menu_2026_11_22.png)

</details>

以上为 Godot 原生界面截图；启动和加载背景使用项目雷暴概念图。截图来源与场景素材署名见[截图台账](desktop-port/godot-spike/screenshots/ATTRIBUTION.md)。

## 分支说明

| 分支 | 用途 |
|------|------|
| `master` | 当前 Godot 主线与试玩验收基线 |
| `dev1` | 日常开发分支 |
| `dev2` | 实验与备用分支 |
| `dev_mobile` | 旧 HTML5 移动端技术线存档 |

## Godot 开发版启动

使用 **Godot 4.6.2 标准版**打开 `godot/project.godot`，完成导入后按 **F5** 运行项目主入口。也可在仓库根目录执行：

```powershell
# Godot 可执行文件已加入 PATH 时
godot --path godot
```

Windows 桌面快捷方式由以下工具安装；将示例引擎路径替换为本机路径：

```powershell
.\godot\tools\install_desktop_shortcut.ps1 -GodotExecutable 'C:\Tools\Godot\Godot_v4.6.2-stable_win64.exe'
```

双击桌面 **Snuffers** 快捷方式进入启动终端。该快捷方式运行本机 Godot 工程；独立 EXE 由 `godot/tools/daily_build.ps1` 另行构建，详情见[构建工具说明](godot/tools/README.md)。

模型和音频等资源的来源见[游戏资产台账](godot/ATTRIBUTION.md)。原始第三方素材按仓库规则单独管理，从源码运行或导出前请准备完整本地资源。

## Godot 键鼠操作

| 操作 | 按键 |
|---|---|
| 移动／疾跑 | `W A S D`／`Shift + W` |
| 跳跃／蓄力跳跃 | `Space`／按住 `Space` |
| 趴下 | `C` |
| 视角／开火／按住开镜 | 鼠标移动／左键／右键 |
| 换弹 | `R` |
| 切枪／武器类别 | 滚轮／`1–6` |
| 可变倍镜倍率 | 支持变倍的瞄具开镜时使用滚轮，如 SR25、M700 |
| 射击模式 | `X`，按武器可用模式切换 |
| 配件模式 | `L`，G17／MPX／SIG516 |
| 投掷 EC-60E | `G` |
| 夜视／装甲／隐形 | `N`／`Q`／`E` |
| 交互／战术地图 | `F`／`M` |
| 呼叫直升机 | `H`，按任务状态开放 |
| 暂停／继续作业 | `Esc` |

暂停菜单支持鼠标、方向键或 `W/S` 选择，`Enter` 确认；设置页面按 `Esc` 返回暂停面板。

## 最近验证

2026-11-22，在本机完整资源工程上通过：

| 检查 | 结果 |
|---|---|
| 加载与暂停集成 | 46 项断言通过 |
| 输入取消与换弹暂停 | 24 项断言通过 |
| 四类换弹场景销毁 | 32 项断言通过 |
| 关联回归 | 32 个测试全部通过 |
| L1 全链 | 251 脚本、56 场景、74 信号契约全绿 |
| 机主试玩验收 | 合格，已批准合入 master |

校验入口为 `godot/tools/check.ps1`；异机运行前按工具说明调整脚本中的 Godot 引擎路径。原生输入测试需要图形窗口，测试入口见 [加载／暂停测试](godot/tests/test_frontend_loading_pause.gd)。

## 当前项目结构

```text
Snuffers/
├── godot/
│   ├── project.godot       # 当前游戏入口
│   ├── autoload/           # 信号、参数、运行时状态与前端服务
│   ├── scenes/             # 玩家、武器、敌人、关卡与 UI
│   ├── scripts/            # GDScript 实现
│   ├── assets/             # 模型、音频、材质与品牌素材
│   ├── tests/              # 契约、集成与回归测试
│   └── tools/              # L1、构建及桌面快捷方式
└── desktop-port/
    ├── godot-spike/        # 设计、交接、验收记录与截图
    └── electron/           # 历史 Web/Electron 构建资料
```

代码许可证见 [LICENSE](LICENSE)，资源遵循各自的资产台账。

## Web／Electron 历史资料

项目于 2026-08-19 更名为《熄烛者》（Snuffers）。以下目录、触屏操作和浏览器打包说明属于旧技术线，保留用于查阅。

<details>
<summary>展开旧 Web／Electron 运行、操作及打包说明</summary>

### 旧线项目结构

```
Snuffers/
├── index.html            # 主游戏文件 (单页应用，全部逻辑内联)
├── css/
│   └── tailwind.css      # Tailwind CSS 样式库
├── js/
│   ├── three.min.js      # Three.js 3D 引擎 (r128)
│   └── cannon.min.js     # Cannon.js 物理引擎 (v0.6.2)
├── img/
│   └── title-bg.jpg      # 标题界面背景图
├── audio/                # 游戏音效 (MP3，含授权清单 LICENSES.md)
├── preview-server.js     # 本地预览服务器 (Node.js)
└── desktop-port/         # Windows 桌面端移植方案与打包骨架
    ├── 01-input-adaptation.md   # 键鼠适配设计
    ├── 02-packaging.md          # 打包方案
    ├── 03-godot-assessment.md   # Godot 重写评估
    └── electron/                # Electron 打包骨架
```

## 运行方式

### 方法 1: 直接打开 (推荐)
双击 `index.html`，使用现代浏览器（Chrome / Edge / Safari）打开即可运行。

> ⚠️ 由于使用了 ES6 模块和本地文件协议，**建议通过本地服务器运行**以获得最佳体验：

### 方法 2: 本地服务器 (更稳定)

#### Python 3
```bash
cd Snuffers
python -m http.server 8080
```
然后访问 `http://localhost:8080`

#### Node.js (若已安装)
```bash
cd Snuffers
node preview-server.js
```
或使用 `npx serve`

#### VS Code
安装 "Live Server" 插件，右键 `index.html` → "Open with Live Server"

## 游戏操作

### 移动端（触屏）

| 操作 | 方式 |
|------|------|
| 视角控制 | 滑动屏幕 |
| 移动 | 左下角虚拟摇杆 |
| 开火 | 左侧红色按钮 |
| 瞄准 | 右下角黄色按钮 |
| 切换武器 | 右下角紫色按钮 (步枪 ↔ 火箭筒) |
| 趴下 | 右侧灰色按钮 |
| 换弹 | 右下角蓝色按钮 |
| 夜视仪 | 顶部绿色按钮 |
| 呼叫直升机 | 右上角黄色按钮 |
| 地图 | 左上角按钮 |
| 使用药包 | 右上角红心按钮 (获得后显示) |
| 音效开关 | 右上角 🔊 圆形按钮（🔇 = 已静音） |

### Windows 桌面端（键鼠）

| 操作 | 按键 |
|------|------|
| 移动 | `W` `A` `S` `D` / 方向键 |
| 视角控制 | 鼠标移动（指针锁定） |
| 开火 | 鼠标左键 |
| 瞄准（开镜） | 鼠标右键 |
| 换弹 | `R` |
| 趴下 | `C` |
| 切换武器 | `1` / `2` (步枪 ↔ 火箭筒) |
| 夜视仪 | `V` |
| 呼叫直升机 | `H` |
| 地图 | `M` |
| 使用药包 | `F` |
| 释放鼠标指针 | `Esc`（再次点击画面重新锁定） |
| 全屏切换 | `F11` |
| 音效开关 | 右上角 🔊 圆形按钮（🔇 = 已静音） |

> 桌面端启动时自动检测输入设备并隐藏触屏控件；手机/平板触屏体验与原版完全一致。

## 音效

自 v0.3.0 起内置完整音效系统（Web Audio API），覆盖步枪、火箭筒、爆炸、换弹、命中、敌人死亡、玩家受伤、脚步、直升机、夜视仪、药包、UI 点击与战场环境音共 13 类音效。

- **音效来源**：全部为免费可商用素材——12 个来自 [Mixkit](https://mixkit.co/license/#sfxFree)（Mixkit Free License，免费商用、无需署名），1 个战场环境音为项目程序合成（自有资产）。详细授权清单见 `audio/LICENSES.md`
- **静音按钮**：游戏内 HUD 右上角 🔊 圆形按钮，点击/触摸切换静音（🔇 = 已静音），触屏与鼠标均可操作；静音状态自动保存到 `localStorage`，下次打开游戏仍然生效
- **离线运行**：全部音频文件位于 `audio/` 目录本地引用；音频加载失败或缺失时游戏静默降级，不影响游玩

## Windows 桌面端（.exe）

桌面端采用「Electron 套壳 + 键鼠适配」路线：同一套游戏代码，零逻辑改动，窗口化原生运行。完整方案见 `desktop-port/` 目录。

### 构建步骤

1. 进入 `desktop-port/electron/` 目录
2. 右键 `build.ps1` → **使用 PowerShell 运行**（脚本自动完成：复制游戏资源 → `npm install` → `electron-builder` 打包）
3. 构建产物输出到 `desktop-port/electron/dist/`：

| 产物 | 说明 |
|------|------|
| `熄烛者-x.x.x-portable.exe` | 绿色便携版，双击即玩，无需安装 |
| `熄烛者-x.x.x-setup.exe` | NSIS 安装包（可选安装目录、桌面/开始菜单快捷方式） |

> 预期产物体积 150–250 MB（含 Electron 运行时）。
> 首次构建需联网下载 Electron 依赖；构建完成后产物完全离线运行。
> 图标 `build/icon.ico` 缺失时使用 Electron 默认图标，不阻塞构建。

## 打包说明

此版本已将所有 CDN 依赖转为本地引用，可完全离线运行。
- Three.js 和 Cannon.js 为官方 CDN 下载的原始文件
- Tailwind CSS 为 CDN 生成的完整样式表
- 背景图片已下载到本地

## 浏览器兼容性

- Chrome 90+
- Edge 90+
- Safari 14+ (iOS 14+)
- Firefox 90+

需要支持 WebGL 和 Touch Events（桌面端为 Pointer Lock）。

</details>
