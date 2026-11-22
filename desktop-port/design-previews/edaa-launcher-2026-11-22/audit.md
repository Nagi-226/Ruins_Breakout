# MiniMax 前端进度与回归核查

2026-11-22 · dev1 · 核查提交 `6ffbc78`（上游 `171a8b6`）及当前工作区；独立审查：frontend_audit。

## 做到了哪里

| 项 | 实际进度 |
|---|---|
| 视觉/交互规划 | `18-frontend-menu-design.md` 已有完整文档，含主菜单、关卡选择、存档、设置 |
| 菜单信号 | Events 新增7个信号，生产代码未连接、未发出 |
| 关卡/威胁登记 | GameConfig 已声明三张地图、威胁色标、解锁关系；生产代码未消费 |
| 存档/进度状态 | GameState 加字段及 reset 默认值；无 SaveManager 或磁盘读写实现 |
| 设置 | 已有契约、范围与默认值；当前 setting_* 副本未被玩家/音频/HUD消费 |
| 实际菜单场景 | main_menu / level_select / save_load / settings 均尚未实现 |
| 实际启动流程 | title_screen 脚本与171a8b6相同，任意键仍进入 main.tscn；project.godot仍是三个既有autoload |

提交和设计文档明确限定本轮“只出设计＋冻结契约，下轮实现”。因此它留下的是规划和地基，不能视为已完成一套游戏菜单。

## 是否弄坏了什么

**6ffbc78 提交本身存在回归；当前工作区的未提交修订已恢复该处。**

提交把 `AIM_SENS_FACTOR`、`FOV_BASE`、`VOL_SFX`、`VOL_LOOP`、`VOL_AMBIENT`、`SFX_PITCH_JITTER` 从 const 改为 var。直接在入口脚本访问 `GameConfig.FOV_BASE` 的光学计算失去编译期常量解析，出现 `Identifier not found: GameConfig`。普通场景启动通过不能证明所有脚本入口都兼容。

独立审查用两个隔离的最小Godot工程、相同实际光学公式作对照：

- HEAD配置：退出码1，编译失败。
- 当前配置：退出码0，计算16倍FOV为5.4913673368。

当前三个未提交文件（18文档、Config、smoke_contracts）恢复六个const、另增setting_*运行时副本并更新断言。本轮只读核查，没有覆盖或提交这些别的Agent改动。若仅重新检出6ffbc78而不保留它们，回归仍会存在。

此外18文档§2.3的旧const→var说明与§6.2修订仍矛盾，应在接入前统一；新增设置副本本身不会让设置生效，需要下一轮适配消费方。未发现本次已测范围内新增玩法回归，不把它表述为所有玩法已经人工通关。

## 本轮刷新验证

| 验证 | 实际结果 | 本地证据 |
|---|---|---|
| 完整串行L1 | PASS，240脚本、53场景 | .kimi-tmp/nov22_frontend_audit/l1_summary.log、l1_full.log |
| 六常量变更对照 | HEAD失败；当前通过 | head_probe.log、current_probe.log；隔离配置副本与run_probe.ps1 |
| 实际三枪原生回归 | 325断言，0失败 | rifles_native_current.log |
| 三枪UI与独立音源 | 63断言，0失败 | rifles_ui_current.log |

以上是本轮技术验证，没有用11-18日志替代本轮验证，也不是连续人工试玩、独立EXE或Tracy验收。

## 本次设计原型

只新增独立设计预览目录，未接入Godot。HTML/CSS/JS和本地Node预览服务不属于游戏运行时。生产接口、参数、入口及原MiniMax脏文件未改。

实际原生浏览器检查：主菜单桌面/窄面板布局；C1M1/C1M2/靶场资料切换；C1M2禁用部署；靶场部署确认展示原型提示；鼠标灵敏度2.0→2.1、反转Y开启；音频类别；恢复默认后2.0与反转Y关闭；Esc返回；MiniMax文档复刻切换；徽记缓显启动序列。

独立审查未见阻断；修复了原型重播时旧计时器未清除的小问题。JS与Node服务语法检查通过；页面、样式、脚本及5图片资源HTTP200。底图为既有场景测绘的局部取景，主图为已批准概念资产。

## 接入前需要完成

先保存并核对现有常量修订，再确定本次视觉方案；按18文档已有契约实现GDScript菜单、场景路由、设置消费方与SaveManager，补真实存档跨进程恢复测试。新方案尚未获游戏接入或master合入授权。
