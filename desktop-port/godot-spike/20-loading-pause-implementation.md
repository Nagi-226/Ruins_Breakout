# 20 — 真实加载界面与游戏暂停菜单

2026-11-22 · dev1 · 机主已验收19的界面与独立图标，要求新增开始作业加载进度及Esc居中选项。

## 完成标准与验证步骤

点击开始作业或简报部署后，雷暴背景上出现真实资源加载条；资源与场景初始化完成，满条的下一帧进入可操作游戏。游戏Esc打开居中的暂停菜单，继续/再次Esc恢复，设置可调整并回到暂停，返回主菜单/退出需确认。

1. W6先用真实开始按钮与Esc事件复现缺失界面的失败断言；W5等RED后写UI。
2. O冻结路径、信号、服务接口；W6实现加载/暂停路由，W5完成对应界面，W1只读审查输入、充能、异步回调及其他暂停状态。
3. 新进度来自ResourceLoader线程状态，初始化期间保留遮罩；场景就绪后才100%，最后一帧满条之后关闭遮罩/恢复游戏。验证单调进度、失败/重复请求不破坏原作业、满条与进入场景顺序。
4. 暂停验证真实玩家/物理与输入冻结、鼠标释放/恢复、设置有效、Esc/导航/取消确认、已有大地图及结算暂停不被抢占。独立交叉审查。
5. W6串行完整L1及所有真实调用方关联测试、原生渲染截图；O精准提交dev1并重启当前开发版供机主试玩。本功能未获master合入授权。

## 文件所有权

- O：本计划、autoload/events.gd与game_config.gd共享契约、交接/精准提交。
- W6 launcher_qa：tests/tools、frontend_manager.gd集成、串行Godot；只读其他业务域，独立审查W5。
- W5 launcher_ui：新增scenes/ui/loading_screen.tscn及pause_menu.tscn、scripts/ui对应脚本，main_menu.gd的开始作业请求；独立审查W6。
- W1 launcher_player：只读审查输入与暂停的实际耦合；确有必要的player变更须由O冻结后再实施。
- W2 pause_weapons：WeaponController、LongGun及rifle/pistol/em120r控制器共五文件的缓存输入取消与换弹计时暂停；等W6真实RED，不运行Godot。

不覆盖已有暂存、艺术/模型/导入编辑。不新增外部依赖或游戏资产，不改关卡构建代码。

## 契约冻结

现有start_operation/start_new_operation保持同步签名与语义，新增异步请求以避免旧调用方时序破坏。

| FrontendManager新增接口 | 语义 |
|---|---|
| request_operation(id,new_campaign=false)->Error | 校验登记/解锁及忙碌状态，显示遮罩并接受异步加载；OK表示请求接受，完成/失败经Events通知 |
| request_new_operation()->Error | 以首关、新作业标志调用request_operation；清进度仍只发生在已校验资源可实例化之后 |
| is_loading()->bool | 当前是否正加载或等待新场景首帧 |
| pause_operation()->bool, resume_operation() | 仅管理本菜单所拥有的暂停；不撤销大地图或结算暂停 |
| is_operation_paused()->bool | 是否由本菜单暂停 |

UI的开始作业改为request_new_operation；Events.level_selected消费方改为request_operation。原start_operation复用完成实际部署/State重置及SceneLink清理，失败仍复用level_deployment_failed。

新增Events：operation_loading_started(level_id)、operation_loading_progress(level_id,progress,phase)、operation_loading_finished(level_id)、operation_loading_failed(level_id,error)，game_pause_requested、game_resume_requested、game_menu_requested、game_quit_requested、game_pause_changed(paused)。phase为resources/scene/ready。

暂停设置复用MainMenu新增导出属性pause_settings_mode=false，普通主菜单语义保持；pause实例入树前设true，初始显示settings，Back/Esc发Events.pause_settings_closed返回居中面板。隐藏的复用菜单不接收键盘，背景使用游戏暗幕，不展示主菜单雷暴图。

W1实际审查发现缓存扳机/点射和EM127G充能会在暂停期间丢松开事件，换弹的SceneTreeTimer默认process_always=true也会继续结算。新增窄Events.gameplay_input_cancelled；manager暂停前清GameState.is_aiming并发既有player_aim_changed(false)和取消事件，不模拟weapon_switched，不改player函数。W2在WeaponController清trigger/burst，LongGun覆写取消充能；仅rifle/pistol/long_gun/em120r的换弹计时统一process_always=false，不改换弹时长/枪栓/其他玩法。新增事件总数11，原63变为74；必须先补真实输入/换弹暂停RED再实施。

W1补充查出Space蓄力/排队也会丢松开事件。O批准极小player消费者：在既有_ready信号接线处订阅gameplay_input_cancelled，新handler仅清_jump_charge_time/_jump_queued/_jump_power_queued，不改变速度或调用_release_jump，不制造新跳跃；由W1在武器工蜂完成后实施，并补真实取消RED/GREEN。旧player Esc分支保持，由manager正常输入传播拦截。

Config新增LOADING_SCREEN_SCENE_PATH、PAUSE_MENU_SCENE_PATH、LOADING_CANVAS_LAYER=120、PAUSE_CANVAS_LAYER=100、LOADING_RESOURCE_PROGRESS_MAX=0.9、LOADING_TIMEOUT_SECONDS=120。路径均为scenes/ui对应文件，背景复用MENU_BACKGROUND_PATH，颜色复用UI_ARCHIVE参数。

ResourceLoader.load_threaded_request/get_status/get已查Godot4.6官方文档。progress数组返回0..1真实比率；只有THREAD_LOAD_LOADED或THREAD_LOAD_FAILED终态才调用get，避免阻塞主线程取未完成资源。成功取PackedScene，失败取空结果以释放线程请求token，再走原失败事件/状态恢复。资源占条前90%，最后阶段表示实际场景初始化边界，不按时间假涨进度。显示满条后再撤遮罩；同步关卡构建仍在主线程，期间保持已绘制加载画面。

暂停菜单CanvasLayer常驻autoload子树，process_mode=ALWAYS；游戏场景由SceneTree.paused冻结。Esc在正式游戏且未被其他系统暂停时由FrontendManager._input处理；暂停菜单自己处理恢复及设置返回，消费事件防止落入player旧释放鼠标逻辑。设置复用现有MainMenu的settings页，返回主屏事件由暂停层转回居中暂停面板。

暂停输入/充能耦合以W1实际调用链为准，不凭猜测增加跨域清理。返回菜单和退出确认仅说明当前未完成作业不会保留，不制造尚未实现的任务存档。

## 返回菜单时的换弹生命周期修正

原生集成44项通过后，verbose发现旧EM120R换弹协程在销毁场景后留下SceneTreeTimer。W6独立最小复现三次真实R输入、销毁玩家、等待原换弹时长，热身后对象数2186→2187→2188；同夹具无R为2184→2184→2184且无ObjectDB退出告警。此问题在无加载服务、无暂停的原控制器中也可复现，须在新返回菜单路径交付前修正。

O冻结可回滚的小改动：W6先补四类换弹销毁无残留RED；W2只在现有rifle/pistol/long_gun/em120r四文件，将内联await改为SceneTreeTimer.timeout的命名Node回调并bind原generation，使用CONNECT_ONE_SHOT。原await后代际检查/weapon_reloaded事件原样放入私有handler；LongGun保留原weapon_id快照。timer仍process_always=false，换弹开始事件、完成时间、枪栓和弹药结算不变。无调用方await _start_reload，公共签名不变，不引入Timer节点或新取消抽象。

API依据：Godot4.6.2 Signal文档及Object析构会在Callable所属Node销毁时断开连接；项目已有命名timeout回调及bind用法。W1独立审查改动，W6重跑实际输入暂停/换弹、菜单返回销毁、对象数稳定性、全部关联测试和L1。原始故障/夹具错误日志保留，测试恢复原settings/progress文件。

W6进一步只读4.6.2 resource_loader.cpp定位错类型加载负例的RefCounted退出残留：get_status不释放用户LoadToken，load_threaded_get才清用户引用；引擎只在IN_PROGRESS状态等待，FAILED终态get安全。O据此细化以上终态规则，批准W6先补失败后token被消费的RED，再仅在FAILED分支调用一次get，原错误反馈与恢复保持。禁止对IN_PROGRESS或INVALID_RESOURCE调用get。该一行修正须重跑实际加载/暂停负例和L1，并由W5独立审查。

## 最终验证

真实加载/暂停46/0、输入/换弹暂停24/0、四类销毁32/0；32项关联回归全部通过。完整串行L1为251脚本/56场景/74信号契约全绿，独立审查无阻断。原生满条帧与暂停选项截图已取得，失败LoadToken及旧换弹SceneTreeTimer残留均已清理；保留完整场景退出时的7 Texture RID渲染器警告，不声称其已解决。已通过桌面快捷方式启动当前开发版，机主随后确认验收合格并授权合入推送master；具体授权、README同步与核验记录见同日交接。
