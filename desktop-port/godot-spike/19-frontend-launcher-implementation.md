# 19 — 已批准前端与桌面启动落地

2026-11-22 · dev1 · 上游18设计/03-handoff-2026-11-22/Codex独立原型。

机主已采纳当前Codex设计，要求当前游戏可启动（含桌面快捷方式），并制作不使用EDAA标识的新图标，体现绝密危险及雷暴的攻击性、压迫感。

## 完成标准与步骤

1. 补真实失败测试：菜单缺失、设置实际消费、持久化/边界、关卡锁定和新作业reset均有运行期失败证据。
2. 用纯GDScript接入原型视觉：主菜单、关卡简报、11项设置、完整资产署名；保留原EDAA徽记启动序列。验证实际场景路由、鼠标和键盘。
3. 设置持久化到settings.json；关卡解锁/完成记录到progress.json。关卡直接部署重置本次作业与SceneLink进程快照，已有通关解锁保持；新作业显式清空关卡记录。验证跨启动设置往返及异常输入。
4. 新图标用SVG母版确定性生成PNG/ICO，配置窗口图标和桌面快捷方式。验证母版不含EDAA星/地球/剑及16–256尺寸层，核对实际LNK目标/工作目录/图标，再启动观察。
5. 分域实现/独立审查、完整串行L1和影响回归通过后精准提交dev1。机主本轮未要求master合入。

## 文件所有权

- O：本计划、Config/Project共享契约、品牌SVG与来源台账、交接/精准提交。
- W5 launcher_ui：UI场景/脚本、背景、HUD和音频设置消费；不写player或共享契约。
- W1 launcher_player：player_controller设置消费和传统三枪倍率；完成后审查W6的新FrontendManager。
- W6 launcher_qa：tests/tools、串行Godot、图标光栅/ICO/桌面快捷方式；获O冻结授权后串行集成新的FrontendManager；独立审查W1/W5实现。

任何人不回退原艺术/导入编辑，保留11-02原暂存。所有Godot工具/测试均由W6串行运行。

## 契约冻结

原六基准保持const；现有setting_*副本用于玩家偏好，默认数值不变。FrontendManager排在Events/GameConfig/GameState之后作为第四autoload，所有跨模块UI请求/设置变化使用已有Events前端信号。

| FrontendManager API | 语义 |
|---|---|
| get_setting(key), set_setting(key,value)->bool, reset_settings() | 11项白名单、类型与finite验证、范围clamp、实际Config副本、事件与落盘 |
| load_settings(path=""), save_settings(path="")->Error | 空路径用GameConfig.SETTINGS_PATH；JSON读写检查错误，不写任意游戏状态 |
| is_level_unlocked(id)->bool | 三关卡登记与实际解锁状态 |
| start_operation(id,new_campaign=false)->Error, start_new_operation()->Error | 先校验关卡/锁定/资源，再清本次作业和SceneLink快照、设置current_level、进入登记场景 |
| show_menu(screen=&"main_menu")->Error, return_to_menu() | 菜单场景路由与Events屏幕切换 |
| load_progress(path=""), save_progress(path="")->Error | 空路径用GameConfig.PROGRESS_PATH；只存官方关卡解锁/完成 |
| can_continue()->bool, get_records()->Array | 本次无真实任务存档时false/空数组；继续按钮显示暂无记录 |

Config新增MENU_SCENE_PATH、MENU_BACKGROUND_PATH、PROGRESS_PATH。切场景侦测使用已核实Godot4.6 SceneTree.scene_changed；正常c1m1穿门进入district_b记录c1m1完成并解锁c1m2；已有mission_completed总线记录当前官方关完成，训练不计任务进度。

部署沿用 `Events.level_selected` 的现有请求语义：关卡选择界面广播、FrontendManager 订阅并调用 start_operation，服务不得再次反发该信号。失败经 `Events.level_deployment_failed(level_id, error)` 通知界面显示错误。枪声音高抖动范围统一为 Config 的 0.0–0.3，与已批准原型一致。

完整任务存档涉及跨进程敌人/拾取/玩家/导演恢复，不把关卡解锁JSON冒充可读取任务存档。本次已批准原型的空归档柜正常展示，未制造可继续记录。

## 图标方案

新设计为倒角黑装甲封板＋对向压制楔＋断裂红能量伤痕＋红封锁刻印。主形大、低细节，母版1024。图标资产独立于世界观机构徽章；窗口、桌面采用新图标，菜单/启动层继续采用已批准EDAA原徽记和雷暴v8概念图。

桌面快捷方式运行Godot GUI引擎的当前项目，不启动编辑器、不经过HTML预览、不出现命令行窗口；图标指向本项目生成ICO。安装工具核对已有快捷方式后创建，现有不同目标的同名项不盲目覆盖。

## 实施验证

原生菜单35/0、设置消费者25/0、管理器79/0；完整L1为246脚本/54场景全绿，29项关联回归最终通过。跨进程设置/关卡记录及标题自动进入菜单通过。桌面LNK已实际启动当前开发版并保留窗口供机主试玩；完整证据与渲染器复核说明见同日交接。机主随后于2026-11-22确认当前版本验收合格，并批准dev1合入推送master；新增加载/暂停的最终门禁见20与同日交接。
