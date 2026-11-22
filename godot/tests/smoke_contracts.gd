## smoke_contracts.gd -- L1 contract assertions for the Godot spike.
##
## Run headless from the project root:
##   godot --headless --path . -s res://tests/smoke_contracts.gd
##
## G2 修复（挂起根因）：G2 契约冻结后 game_state.gd 的 _ready 编译期引用
## Events.enemy_died，-s 模式 autoload 节点不存在 → 成员解析失败 → 编译报错
## → _init 中途流产 → quit() 永不执行 → headless 挂起。
## 现沿用 tests/check_scripts.gd 既定模式：_init 仅 call_deferred，先把
## autoload 三件套以正确名字挂到 root（编译期标识符与运行时节点双双就绪），
## 再跑断言；任何路径（含 autoload 装载失败）都保证到达 quit()。
##
## 注意：本脚本自身在 -s 启动时先于任何节点挂载被编译，因此脚本体内禁止直接
## 引用 Events/GameConfig/GameState 标识符——一律经手动挂载的实例动态访问
## （locals 保持非类型化，静态成员检查本来就看不穿动态引用）。
##
## Prints one PASS/FAIL line per assertion; quit(1) if any FAIL.
extends SceneTree

## 顺序敏感：game_state.gd 编译期引用 Events / GameConfig。
const AUTOLOADS: Array = [
	["Events", "res://autoload/events.gd"],
	["GameConfig", "res://autoload/game_config.gd"],
	["GameState", "res://autoload/game_state.gd"],
]

var _failures: int = 0
var _autoload_nodes: Array = []


func _assert(condition: bool, label: String) -> void:
	if condition:
		print("PASS: " + label)
	else:
		_failures += 1
		print("FAIL: " + label)


func _init() -> void:
	# root 在 _init 内未就绪，推迟到首帧执行（与 check_scripts.gd 同模式）。
	call_deferred("_run")


func _run() -> void:
	if not _recreate_autoloads():
		_free_autoloads()
		print("smoke_contracts: autoload setup FAILED")
		quit(1)
		return

	# 非类型化局部引用（Variant），动态成员访问。
	var events = _autoload_nodes[0]
	var config = _autoload_nodes[1]
	var state = _autoload_nodes[2]

	# -- game_config.gd: frozen feel parameters must keep contract values --
	_assert(config.SPEED_STAND == 4.5, "game_config.gd SPEED_STAND == 4.5")
	_assert(config.RIFLE_FIRE_INTERVAL == 0.075, "game_config.gd RIFLE_FIRE_INTERVAL == 0.075 (800 RPM, 2026-10-19 机主裁决)")
	_assert(config.RIFLE_SEMI_FIRE_INTERVAL == 0.1, "game_config.gd RIFLE_SEMI_FIRE_INTERVAL == 0.1 (半自动维持原档)")
	# G2 冻结新增参数全量锁定（commit 99dc010；RPG 后坐/步兵调参/狙杀 lethal/UI 动效四组）。
	# 步枪后坐组（网页版永久上跳缺陷修正，Godot 版指数恢复）
	_assert(config.RIFLE_RECOIL_RECOVER_RATE == 6.0, "game_config.gd RIFLE_RECOIL_RECOVER_RATE == 6.0")
	_assert(config.RIFLE_RECOIL_VIEW_ROT == 2.25, "game_config.gd RIFLE_RECOIL_VIEW_ROT == 2.25")
	_assert(config.RIFLE_RECOIL_VIEW_Y_FACTOR == 0.025, "game_config.gd RIFLE_RECOIL_VIEW_Y_FACTOR == 0.025")
	_assert(config.RIFLE_RECOIL_VIEW_Z_FACTOR == 0.05, "game_config.gd RIFLE_RECOIL_VIEW_Z_FACTOR == 0.05")
	# EM-40G「滚雷」榴弹组（2026-10-22 机主立项并入步枪第四档；旧 RPG_RECOIL_* / RPG_EXPLODE_* 组随 RPG 退役移除）
	_assert(config.GRENADE_AMMO == 200, "game_config.gd GRENADE_AMMO == 200")
	_assert(config.GRENADE_FIRE_INTERVAL == 0.8, "game_config.gd GRENADE_FIRE_INTERVAL == 0.8")
	_assert(config.GRENADE_PROJECTILE_SPEED == 90.0, "game_config.gd GRENADE_PROJECTILE_SPEED == 90.0")
	_assert(config.GRENADE_LAUNCH_FORWARD == 0.7, "game_config.gd GRENADE_LAUNCH_FORWARD == 0.7")
	_assert(config.GRENADE_LAUNCH_DROP == 0.15, "game_config.gd GRENADE_LAUNCH_DROP == 0.15")
	_assert(config.GRENADE_EXPLODE_RADIUS == 15.0, "game_config.gd GRENADE_EXPLODE_RADIUS == 15.0 (2026-10-25 机主裁决：15m 外无伤)")
	_assert(config.GRENADE_EXPLODE_KILL_RADIUS == 10.0, "game_config.gd GRENADE_EXPLODE_KILL_RADIUS == 10.0 (2026-10-25 机主裁决：10m 内 750)")
	_assert(config.GRENADE_EXPLODE_KILL_DAMAGE == 750.0, "game_config.gd GRENADE_EXPLODE_KILL_DAMAGE == 750.0 (2026-10-25 机主裁决：9999 定值退役)")
	_assert(config.GRENADE_EXPLODE_FALLOFF_FACTOR == 0.5, "game_config.gd GRENADE_EXPLODE_FALLOFF_FACTOR == 0.5 (10-15m 半伤 375)")
	_assert(config.GRENADE_BUNKER_RADIUS_BONUS == 5.0, "game_config.gd GRENADE_BUNKER_RADIUS_BONUS == 5.0")
	_assert(config.GRENADE_EXPLODE_DAMAGE == 750.0, "game_config.gd GRENADE_EXPLODE_DAMAGE == 750.0 (2026-10-25 机主裁决：与必杀圈同基)")
	_assert(config.GRENADE_EXPLODE_BELOW_Y == -10.0, "game_config.gd GRENADE_EXPLODE_BELOW_Y == -10.0")
	# 弹药口径伤害组（2026-10-22 机主裁决：伤害绑弹药不绑枪；EC-68=75 / EC-57=45）
	_assert(config.AMMO_DMG_EC68 == 75.0, "game_config.gd AMMO_DMG_EC68 == 75.0")
	_assert(config.AMMO_DMG_EC57 == 45.0, "game_config.gd AMMO_DMG_EC57 == 45.0")
	_assert(config.AMMO_DMG_EC12_PELLET == 30.0, "game_config.gd AMMO_DMG_EC12_PELLET == 30.0")
	_assert(config.DMR_DAMAGE_BODY == 90.0, "EM-68D owner-specified 90 damage; EC-68 rifle remains 75")
	_assert(config.DMR_MAG == 60 and config.DMR_SEMI_FIRE_INTERVAL == 0.22, "EM-68D 60-round semi configuration")
	_assert(config.DMR_ADS_FOV == 35.0 and config.DMR_RANGE == 180.0, "EM-68D ADS and range")
	_assert(config.EM86_MAG == 45 and config.EM86_RESERVE == 4500, "EM-86 shared 45-round magazines and EC-86 reserve")
	_assert(config.EM86S_DAMAGE_BODY == 240.0 and config.EM86B_DAMAGE_BODY == 120.0 and config.EM86D_DAMAGE_BODY == 180.0, "EM-86S/B/D owner-specified damage")
	_assert(is_equal_approx(config.EM86B_BURST_FIRE_INTERVAL, 60.0 / 900.0) and is_equal_approx(config.EM86B_FIRE_INTERVAL, 60.0 / 650.0), "EM-86B burst 900 RPM and auto 650 RPM")
	_assert(config.EM86S_SCOPE_FOVS == [35.0, 17.5, 8.75] and config.EM86D_ADS_FOV == 35.0, "EM-86S 8/16/32x and EM-86D 8x scope FOVs")
	_assert(config.PISTOL_RESERVE == 3000 and config.PISTOL_RESERVE_MAX == 3000, "EC-57 shared reserve and pickup capacity are 3000 rounds")
	_assert(config.EM57S2_MAG == 200 and config.EM57S2_DAMAGE_BODY == 45.0 and is_equal_approx(config.EM57S2_FIRE_INTERVAL, 0.05), "EM-57S-2 200 rounds, 45 damage and 1200 RPM")
	_assert(config.EM86M_MAG == 500 and config.EM86M_DAMAGE_BODY == 180.0 and is_equal_approx(config.EM86M_FIRE_INTERVAL, 0.075), "EM-86M 500 rounds, 180 damage and 800 RPM")
	_assert(config.EM40T1_MAG == 20 and config.EM40T1_ADS_FOV == 35.0 and config.GRENADE_AMMO == 200, "EM-40T-1 20-round magazine, full-screen scope and shared EC-40 pool")
	_assert(config.EM127G_DAMAGE_BODY == 450.0 and config.EM127G_MAG == 30 and config.EM127G_SCOPE_FOVS == [17.5, 8.75, 4.375], "EM-127G 450 damage, 30 rounds and 16/32/64x scope")
	_assert(config.EM12G2_MAG == 64 and is_equal_approx(config.EM12G2_FIRE_INTERVAL, 60.0 / 650.0), "EM-12G-2 64-round drum and 650 RPM")
	_assert(config.SHOTGUN_MAG == 32 and config.SHOTGUN_PELLET_COUNT == 12, "EM-12G-1 32 rounds and twelve pellets")
	_assert(config.SHOTGUN_FIRE_INTERVAL == 0.12 and config.SHOTGUN_RANGE == 50.0, "EM-12G-1 500 RPM and 50m")
	_assert(config.SHOTGUN_SPREAD_START == 15.0, "EM-12G-1 spread starts beyond 15m")
	_assert(config.SHOTGUN_RESERVE == 160 and config.SHOTGUN_AMMO_PICKUP_ROUNDS == 32, "EM-12G-1 reserve and pickup")
	# 榴弹爆炸特效组（2026-10-22 机主立项：程序化多层组合替换灰盒占位橙球）
	_assert(config.EXPLOSION_FX_POOL == 3, "game_config.gd EXPLOSION_FX_POOL == 3")
	_assert(config.EXPLOSION_FX_FLASH_ENERGY == 120.0, "game_config.gd EXPLOSION_FX_FLASH_ENERGY == 120.0")
	_assert(config.EXPLOSION_FX_FLASH_RANGE == 18.0, "game_config.gd EXPLOSION_FX_FLASH_RANGE == 18.0")
	_assert(config.EXPLOSION_FX_FLASH_LIFETIME == 0.35, "game_config.gd EXPLOSION_FX_FLASH_LIFETIME == 0.35")
	_assert(config.EXPLOSION_FX_FIREBALL_SIZE == 7.0, "game_config.gd EXPLOSION_FX_FIREBALL_SIZE == 7.0")
	_assert(config.EXPLOSION_FX_FIREBALL_LIFETIME == 0.55, "game_config.gd EXPLOSION_FX_FIREBALL_LIFETIME == 0.55")
	_assert(config.EXPLOSION_FX_FIREBALL_QUADS == 3, "game_config.gd EXPLOSION_FX_FIREBALL_QUADS == 3")
	_assert(config.EXPLOSION_FX_SMOKE_COUNT == 7, "game_config.gd EXPLOSION_FX_SMOKE_COUNT == 7")
	_assert(config.EXPLOSION_FX_SMOKE_SIZE == 5.0, "game_config.gd EXPLOSION_FX_SMOKE_SIZE == 5.0")
	_assert(config.EXPLOSION_FX_SMOKE_LIFETIME == 2.2, "game_config.gd EXPLOSION_FX_SMOKE_LIFETIME == 2.2")
	_assert(config.EXPLOSION_FX_SMOKE_RISE == 2.5, "game_config.gd EXPLOSION_FX_SMOKE_RISE == 2.5")
	_assert(config.EXPLOSION_FX_SPARK_COUNT == 28, "game_config.gd EXPLOSION_FX_SPARK_COUNT == 28")
	_assert(config.EXPLOSION_FX_SPARK_LIFETIME == 0.8, "game_config.gd EXPLOSION_FX_SPARK_LIFETIME == 0.8")
	_assert(config.EXPLOSION_FX_SPARK_VELOCITY_MIN == 6.0, "game_config.gd EXPLOSION_FX_SPARK_VELOCITY_MIN == 6.0")
	_assert(config.EXPLOSION_FX_SPARK_VELOCITY_MAX == 16.0, "game_config.gd EXPLOSION_FX_SPARK_VELOCITY_MAX == 16.0")
	_assert(config.EXPLOSION_FX_SPARK_SCALE_MIN == 0.03, "game_config.gd EXPLOSION_FX_SPARK_SCALE_MIN == 0.03")
	_assert(config.EXPLOSION_FX_SPARK_SCALE_MAX == 0.09, "game_config.gd EXPLOSION_FX_SPARK_SCALE_MAX == 0.09")
	_assert(config.EXPLOSION_FX_RING_SIZE == 12.0, "game_config.gd EXPLOSION_FX_RING_SIZE == 12.0")
	_assert(config.EXPLOSION_FX_RING_LIFETIME == 0.45, "game_config.gd EXPLOSION_FX_RING_LIFETIME == 0.45")
	_assert(config.EXPLOSION_FX_SCORCH_SIZE == 6.0, "game_config.gd EXPLOSION_FX_SCORCH_SIZE == 6.0")
	_assert(config.EXPLOSION_FX_SCORCH_POOL == 8, "game_config.gd EXPLOSION_FX_SCORCH_POOL == 8")
	_assert(config.EXPLOSION_FX_SCORCH_MAX_HEIGHT == 2.5, "game_config.gd EXPLOSION_FX_SCORCH_MAX_HEIGHT == 2.5")
	# 寄生体宿主强化（2026-10-22 机主裁决 50→150）
	_assert(config.INFANTRY_HP == 150.0, "game_config.gd INFANTRY_HP == 150.0")
	# 步兵行为调参组（G2 冻结自 W3 脚本常量迁入）
	_assert(config.INFANTRY_PATROL_RADIUS == 40.0, "game_config.gd INFANTRY_PATROL_RADIUS == 40.0")
	_assert(config.INFANTRY_ALERT_DELAY == 1.0, "game_config.gd INFANTRY_ALERT_DELAY == 1.0")
	_assert(config.INFANTRY_COVER_SEARCH_RADIUS == 25.0, "game_config.gd INFANTRY_COVER_SEARCH_RADIUS == 25.0")
	_assert(config.INFANTRY_COVER_MIN_DIST == 8.0, "game_config.gd INFANTRY_COVER_MIN_DIST == 8.0")
	_assert(config.INFANTRY_COVER_ARRIVE_DIST == 1.5, "game_config.gd INFANTRY_COVER_ARRIVE_DIST == 1.5")
	_assert(config.INFANTRY_COVER_SCORE_DIST == 0.5, "game_config.gd INFANTRY_COVER_SCORE_DIST == 0.5")
	_assert(config.INFANTRY_COVER_SCORE_ALIGN == 10.0, "game_config.gd INFANTRY_COVER_SCORE_ALIGN == 10.0")
	_assert(config.INFANTRY_PEEK_FIRE_DELAY == 0.5, "game_config.gd INFANTRY_PEEK_FIRE_DELAY == 0.5")
	_assert(config.INFANTRY_PEEK_CYCLE_TIME == 1.0, "game_config.gd INFANTRY_PEEK_CYCLE_TIME == 1.0")
	_assert(config.INFANTRY_PEEK_REPEAT_CHANCE == 0.3, "game_config.gd INFANTRY_PEEK_REPEAT_CHANCE == 0.3")
	_assert(config.INFANTRY_PEEK_ENGAGE_TIME == 1.5, "game_config.gd INFANTRY_PEEK_ENGAGE_TIME == 1.5")
	_assert(config.INFANTRY_ALERT_ENGAGE_TIME == 2.0, "game_config.gd INFANTRY_ALERT_ENGAGE_TIME == 2.0")
	# 2026-10-22 机主裁决：交战逼近/孢子分界 8→10（10m 内优先近身攻击）
	_assert(config.INFANTRY_ENGAGE_APPROACH_DIST == 10.0, "game_config.gd INFANTRY_ENGAGE_APPROACH_DIST == 10.0")
	_assert(config.INFANTRY_ENGAGE_BACKOFF_DIST == 5.0, "game_config.gd INFANTRY_ENGAGE_BACKOFF_DIST == 5.0")
	# 2026-10-22 机主裁决：孢子射程 10→15，且必须已发现玩家（视线确认）才出手；盲射旁路退役（隔墙出声根因）
	_assert(config.INFANTRY_SPORE_RANGE == 15.0, "game_config.gd INFANTRY_SPORE_RANGE == 15.0")
	_assert(config.INFANTRY_MELEE_RANGE == 2.2, "game_config.gd INFANTRY_MELEE_RANGE == 2.2")
	_assert(config.INFANTRY_MELEE_DAMAGE == 15.0, "game_config.gd INFANTRY_MELEE_DAMAGE == 15.0")
	_assert(config.INFANTRY_MELEE_INTERVAL == 1.0, "game_config.gd INFANTRY_MELEE_INTERVAL == 1.0")
	_assert(config.INFANTRY_FALLBACK_COVER_DIST == 5.0, "game_config.gd INFANTRY_FALLBACK_COVER_DIST == 5.0")
	_assert(config.INFANTRY_COMPANION_COVER_DIST == 5.0, "game_config.gd INFANTRY_COMPANION_COVER_DIST == 5.0")
	_assert(config.INFANTRY_COMPANION_ENGAGE_TIME == 10.0, "game_config.gd INFANTRY_COMPANION_ENGAGE_TIME == 10.0")
	# 碉堡机枪（G2 冻结；停火裁决采 A，机主签字）
	_assert(config.BUNKER_MG_DAMAGE_RAND == 3.0, "game_config.gd BUNKER_MG_DAMAGE_RAND == 3.0")
	_assert(config.BUNKER_PRONE_CEASEFIRE_TIME == 7.0, "game_config.gd BUNKER_PRONE_CEASEFIRE_TIME == 7.0")
	# 狙击手 lethal 组（§6 死代码裁决参数化）
	_assert(config.SNIPER_LETHAL == true, "game_config.gd SNIPER_LETHAL == true")
	_assert(config.SNIPER_KILL_DAMAGE == 999.0, "game_config.gd SNIPER_KILL_DAMAGE == 999.0")
	_assert(config.SNIPER_NON_LETHAL_DAMAGE == 8.0, "game_config.gd SNIPER_NON_LETHAL_DAMAGE == 8.0")
	# UI 反馈动效组（G2 冻结自 W5 脚本常量迁入）
	_assert(config.CROSSHAIR_HIT_SCALE == 1.3, "game_config.gd CROSSHAIR_HIT_SCALE == 1.3")
	_assert(config.CROSSHAIR_HEADSHOT_SCALE == 1.8, "game_config.gd CROSSHAIR_HEADSHOT_SCALE == 1.8")
	_assert(config.CROSSHAIR_PULSE_HOLD == 0.06, "game_config.gd CROSSHAIR_PULSE_HOLD == 0.06")
	_assert(config.MESSAGE_HOLD_TIME == 0.8, "game_config.gd MESSAGE_HOLD_TIME == 0.8")
	_assert(config.DAMAGE_FLASH_PEAK_ALPHA == 0.35, "game_config.gd DAMAGE_FLASH_PEAK_ALPHA == 0.35")
	_assert(config.DAMAGE_FLASH_FADE_TIME == 0.4, "game_config.gd DAMAGE_FLASH_FADE_TIME == 0.4")
	_assert(config.KILL_FEEDBACK_HOLD_TIME == 0.6, "game_config.gd KILL_FEEDBACK_HOLD_TIME == 0.6")

	# -- events.gd: signal bus must expose the contracted signals --
	_assert(events.has_signal(&"weapon_fired"), "events.gd has signal weapon_fired")
	_assert(events.has_signal(&"game_over"), "events.gd has signal game_over")
	# G2 冻结新增信号（5 个）。
	_assert(events.has_signal(&"player_moving_changed"), "events.gd has signal player_moving_changed")
	_assert(events.has_signal(&"rpg_exploded"), "events.gd has signal rpg_exploded")
	_assert(events.has_signal(&"damage_dealt"), "events.gd has signal damage_dealt")
	_assert(events.has_signal(&"bunker_destroyed"), "events.gd has signal bunker_destroyed")
	_assert(events.has_signal(&"enemy_fired"), "events.gd has signal enemy_fired")
	# 表现层三件套新增信号（§11.1 A 方案，2026-08-19 冻结）。
	_assert(events.has_signal(&"player_hit_direction"), "events.gd has signal player_hit_direction")
	# 拾取契约新增信号（2026-10-07 冻结）。
	_assert(events.has_signal(&"battery_picked"), "events.gd has signal battery_picked")
	_assert(events.has_signal(&"shotgun_ammo_picked"), "events.gd has signal shotgun_ammo_picked")
	_assert(events.has_signal(&"intel_picked"), "events.gd has signal intel_picked")

	# -- 表现层三件套参数（2026-08-19 冻结新增）--
	_assert(config.TRACER_LIFETIME == 0.06, "game_config.gd TRACER_LIFETIME == 0.06")
	_assert(config.TRACER_WIDTH == 0.03, "game_config.gd TRACER_WIDTH == 0.03")
	_assert(config.MUZZLE_FLASH_LIFETIME == 0.05, "game_config.gd MUZZLE_FLASH_LIFETIME == 0.05")
	_assert(config.MUZZLE_FLASH_ENERGY == 2.0, "game_config.gd MUZZLE_FLASH_ENERGY == 2.0")
	_assert(config.DAMAGE_ARC_SHOW_TIME == 1.0, "game_config.gd DAMAGE_ARC_SHOW_TIME == 1.0")

	# -- 拾取契约（2026-10-07 冻结：居民区室内补给 = 电池组/医疗注射/取证终端，无 RPG）--
	_assert(config.BATTERY_PICKUP_ROUNDS == 300, "game_config.gd BATTERY_PICKUP_ROUNDS == 300")
	_assert(config.PICKUP_TRIGGER_RADIUS == 0.7, "game_config.gd PICKUP_TRIGGER_RADIUS == 0.7")
	_assert(config.PICKUP_BOB_AMP == 0.05, "game_config.gd PICKUP_BOB_AMP == 0.05")
	_assert(config.PICKUP_BOB_HZ == 1.2, "game_config.gd PICKUP_BOB_HZ == 1.2")
	_assert(config.PICKUP_SPIN_DEG == 45.0, "game_config.gd PICKUP_SPIN_DEG == 45.0")

	# -- game_state.gd: reset() must restore the single HP pool (2026-10-21 单一生命值制) --
	# 挂载时 _ready 已跑过一次 reset()（含 Events.enemy_died 连接）；再调一次验证幂等。
	state.reset()
	_assert(state.hp == config.HEALTH_MAX, "game_state.gd reset() hp == HEALTH_MAX")
	_assert(state.armor == config.ARMOR_MAX, "game_state.gd reset() armor == ARMOR_MAX")
	for entry: Array in [[&"rifle", config.RIFLE_MAG], [&"pistol", config.PISTOL_MAG], [&"g17", config.G17_MAG], [&"mpx", config.MPX_MAG], [&"dmr", config.DMR_MAG], [&"shotgun", config.SHOTGUN_MAG], [&"spas12", config.SPAS12_MAG], [&"smg", config.SMG_MAG], [&"em57s2", config.EM57S2_MAG], [&"lmg", config.LMG_MAG], [&"magnum", config.MAGNUM_MAG], [&"em86s", config.EM86_MAG], [&"em86b", config.EM86_MAG], [&"em86d", config.EM86_MAG], [&"em86m", config.EM86M_MAG], [&"em127g", config.EM127G_MAG], [&"em127m", config.EM127M_MAG], [&"em12g2", config.EM12G2_MAG]]:
		_assert(int(state.get(String(entry[0]) + "_mag")) == int(entry[1]) - 1 and state.weapon_chambered.get(entry[0], false) == true, "%s reset preserves M total as M-1 container plus one chamber" % entry[0])
	_assert(state.weapon_chambered.size() == 21 and not state.weapon_chambered.has(&"em120r") and not state.weapon_chambered.has(&"em40t1"), "reset chamber state covers exactly twenty-one guns and excludes missiles/grenades")
	for entry: Array in [[&"sig516", config.SIG516_MAG - 1], [&"sr25", config.SR25_MAG - 1], [&"m700", config.M700_MAG]]:
		_assert(int(state.get(String(entry[0]) + "_mag")) == int(entry[1]) and state.weapon_chambered.get(entry[0], false) == true, "%s reset includes its independent conventional magazine and chamber contract" % entry[0])
	_assert(events.has_signal(&"weapon_accessory_mode_changed") and state.weapon_accessory_modes == {&"g17": &"laser", &"mpx": &"laser", &"sig516": &"laser"}, "accessory contract exposes mode events and resets all three guns to laser")
	# 取证终端计数（2026-10-07 冻结新增状态字段）：reset() 必须归零（换图/重开不串档）。
	_assert(state.intel == 0, "game_state.gd reset() intel == 0")

	# -- 2026-11-22 前端启动界面契约冻结（设计文档 18 §6）--
	# ① events.gd 新增前端信号组（8 个，含原生部署失败反馈）
	for sig_name: StringName in [&"menu_screen_changed", &"level_selected", &"level_unlocked",
			&"save_written", &"save_loaded", &"save_deleted", &"settings_changed", &"level_deployment_failed"]:
		_assert(events.has_signal(sig_name), "events.gd exposes frontend signal " + String(sig_name))
	# 用脚本级信号清单计数（get_signal_list() 会混入 Node 内建信号，不可用）
	var declared_signals: Array = events.get_script().get_script_signal_list()
	_assert(declared_signals.size() == 74, "events.gd declares 74 signals (63 + 11 loading/pause)")
	for sig_name: StringName in [&"operation_loading_started", &"operation_loading_progress",
			&"operation_loading_finished", &"operation_loading_failed", &"game_pause_requested",
			&"game_resume_requested", &"game_menu_requested", &"game_quit_requested",
			&"game_pause_changed", &"pause_settings_closed", &"gameplay_input_cancelled"]:
		_assert(events.has_signal(sig_name), "events.gd exposes loading/pause signal " + String(sig_name))
	_assert(ResourceLoader.exists(config.LOADING_SCREEN_SCENE_PATH) and ResourceLoader.exists(config.PAUSE_MENU_SCENE_PATH), "native loading and pause scenes exist at their frozen paths")
	_assert(config.LOADING_CANVAS_LAYER > config.PAUSE_CANVAS_LAYER and config.PAUSE_CANVAS_LAYER > 0, "loading always covers the pause layer")
	_assert(config.LOADING_RESOURCE_PROGRESS_MAX == 0.9 and config.LOADING_TIMEOUT_SECONDS == 120.0, "real resource progress reserves its final scene-readiness phase")

	# ② game_config.gd 关卡登记表：三关条目 + 字段完整性
	var registry = config.LEVEL_REGISTRY
	_assert(registry.size() == 3, "game_config.gd LEVEL_REGISTRY has 3 entries (2 official + range)")
	_assert(registry.has(&"c1m1") and registry.has(&"c1m2") and registry.has(&"range"),
		"game_config.gd LEVEL_REGISTRY holds c1m1 / c1m2 / range")
	for lid: StringName in [&"c1m1", &"c1m2", &"range"]:
		var rec: Dictionary = registry[lid]
		for field: String in ["code", "name_cn", "name_en", "scene_path", "threat_tier",
				"response_level", "order_index", "is_official", "preview_map", "preview_calib",
				"brief", "area", "garrison"]:
			_assert(rec.has(field), "LEVEL_REGISTRY[%s] has field %s" % [String(lid), field])
		_assert(ResourceLoader.exists(rec["scene_path"]),
			"LEVEL_REGISTRY[%s].scene_path exists on disk" % String(lid))
		_assert(FileAccess.file_exists(rec["preview_map"]),
			"LEVEL_REGISTRY[%s].preview_map exists on disk" % String(lid))
		_assert(FileAccess.file_exists(rec["preview_calib"]),
			"LEVEL_REGISTRY[%s].preview_calib exists on disk" % String(lid))
	_assert(String(registry[&"c1m1"]["scene_path"]) == "res://scenes/levels/street_playable.tscn",
		"LEVEL_REGISTRY c1m1 maps to street_playable.tscn")
	_assert(String(registry[&"c1m2"]["scene_path"]) == "res://scenes/levels/district_b.tscn",
		"LEVEL_REGISTRY c1m2 maps to district_b.tscn")
	_assert(String(registry[&"range"]["scene_path"]) == "res://scenes/levels/weapons_range.tscn",
		"LEVEL_REGISTRY range maps to weapons_range.tscn")
	_assert(bool(registry[&"range"]["is_official"]) == false and bool(registry[&"c1m1"]["is_official"]) == true,
		"LEVEL_REGISTRY marks range as non-official and c1m1 as official")
	_assert(config.LEVEL_ORDER.size() == 3 and config.LEVEL_ORDER[0] == &"c1m1" and config.LEVEL_ORDER[1] == &"c1m2",
		"game_config.gd LEVEL_ORDER chains c1m1 -> c1m2 -> range")

	# ③ 威胁六级色标（设定 v0.9.2 灰/绿/蓝/紫/金/红）
	var tiers = config.THREAT_TIER_COLORS
	_assert(tiers.size() == 6, "game_config.gd THREAT_TIER_COLORS has 6 tiers")
	for tname: StringName in [&"gray", &"green", &"blue", &"purple", &"amber", &"red"]:
		_assert(tiers.has(tname), "THREAT_TIER_COLORS has tier " + String(tname))
		_assert(config.THREAT_TIER_NAMES.has(tname), "THREAT_TIER_NAMES has tier " + String(tname))
	_assert(tiers[&"blue"] == Color(0.2392, 0.3529, 0.5490), "threat tier blue == #3d5a8c")
	_assert(tiers[&"purple"] == Color(0.3020, 0.3216, 0.5255), "threat tier purple == #4d5286")
	_assert(tiers[&"red"] == Color(0.6392, 0.1686, 0.1412), "threat tier red == #a32b24")

	# ④ 档案页配色直译（设定档案页 CSS 变量）
	_assert(config.UI_ARCHIVE_BG == Color(0.0392, 0.0431, 0.0510), "UI_ARCHIVE_BG == #0a0b0d")
	_assert(config.UI_ARCHIVE_PANEL == Color(0.0706, 0.0784, 0.0941), "UI_ARCHIVE_PANEL == #121418")
	_assert(config.UI_ARCHIVE_BORDER == Color(0.1529, 0.1686, 0.2000), "UI_ARCHIVE_BORDER == #272b33")
	_assert(config.UI_ARCHIVE_TEXT == Color(0.8471, 0.8471, 0.8235), "UI_ARCHIVE_TEXT == #d8d8d2")
	_assert(config.UI_ARCHIVE_ACCENT == Color(0.7882, 0.6078, 0.2471), "UI_ARCHIVE_ACCENT == #c99b3f")
	_assert(config.UI_HUD_CYAN == Color(0.4, 0.95, 1.0), "UI_HUD_CYAN matches in-game HUD accent")

	# ⑤ 存档与设置约定
	_assert(String(config.SAVE_DIR) == "user://saves/", "SAVE_DIR == user://saves/")
	_assert(int(config.SAVE_SLOT_COUNT) == 3, "SAVE_SLOT_COUNT == 3")
	_assert(config.SAVE_AUTO_SLOT_ID == &"auto", "SAVE_AUTO_SLOT_ID == auto")
	_assert(int(config.SAVE_FORMAT_VERSION) == 1, "SAVE_FORMAT_VERSION == 1")
	_assert(String(config.SETTINGS_PATH) == "user://settings.json", "SETTINGS_PATH == user://settings.json")
	_assert(config.SETTING_KEYS.size() == 11, "SETTING_KEYS lists 11 setting ids")

	# ⑥ 契约基准常量不变 + 玩家可调副本默认值等于基准
	# ★ 基准常量必须保持 const：tests/test_conventional_rifles.gd:496 在 -s 模式直接引用
	#   GameConfig.FOV_BASE，const 才能编译期解析（tools/README 坑 #5）。已实证：改成 var
	#   会让该测试直接编译失败「Identifier not found: GameConfig」。
	_assert(float(config.FOV_BASE) == 75.0, "FOV_BASE baseline still 75.0")
	_assert(float(config.AIM_SENS_FACTOR) == 0.3, "AIM_SENS_FACTOR baseline still 0.3")
	_assert(float(config.VOL_SFX) == 0.8, "VOL_SFX baseline still 0.8")
	_assert(float(config.VOL_LOOP) == 0.4, "VOL_LOOP baseline still 0.4")
	_assert(float(config.VOL_AMBIENT) == 0.25, "VOL_AMBIENT baseline still 0.25")
	_assert(float(config.SFX_PITCH_JITTER) == 0.1, "SFX_PITCH_JITTER baseline still 0.1")
	_assert(float(config.view_sensitivity) == 2.0, "view_sensitivity default still 2.0")
	_assert(float(config.setting_fov) == float(config.FOV_BASE), "setting_fov default equals FOV_BASE baseline")
	_assert(float(config.setting_ads_sensitivity) == float(config.AIM_SENS_FACTOR),
		"setting_ads_sensitivity default equals AIM_SENS_FACTOR baseline")
	_assert(float(config.setting_vol_sfx) == float(config.VOL_SFX), "setting_vol_sfx default equals VOL_SFX baseline")
	_assert(float(config.setting_vol_loop) == float(config.VOL_LOOP), "setting_vol_loop default equals VOL_LOOP baseline")
	_assert(float(config.setting_vol_ambient) == float(config.VOL_AMBIENT),
		"setting_vol_ambient default equals VOL_AMBIENT baseline")
	_assert(float(config.setting_sfx_pitch_jitter) == float(config.SFX_PITCH_JITTER),
		"setting_sfx_pitch_jitter default equals SFX_PITCH_JITTER baseline")
	_assert(float(config.setting_vol_master) == 1.0, "setting_vol_master default == 1.0")
	_assert(bool(config.setting_invert_y) == false, "setting_invert_y default == false")
	_assert(bool(config.setting_show_minimap) == true, "setting_show_minimap default == true")
	_assert(bool(config.setting_show_damage_numbers) == true, "setting_show_damage_numbers default == true")

	# ⑦ game_state.gd 关卡进度字段
	_assert(state.current_level == &"", "game_state.gd reset() current_level cleared")
	_assert(state.levels_unlocked.size() == 2 and state.levels_unlocked.has(&"c1m1")
			and state.levels_unlocked.has(&"range"),
		"game_state.gd reset() unlocks c1m1 and range only")
	_assert(state.levels_completed.size() == 0, "game_state.gd reset() keeps no completed level")
	# 进度不被 reset() 清掉：模拟完成 c1m1 后解锁 c1m2，再 reset() 应仍保留。
	state.levels_completed[&"c1m1"] = true
	state.levels_unlocked[&"c1m2"] = true
	state.reset()
	_assert(state.levels_completed.has(&"c1m1") and state.levels_unlocked.has(&"c1m2"),
		"game_state.gd reset() preserves level progress across mission restart")

	_free_autoloads()

	if _failures > 0:
		print("smoke_contracts: " + str(_failures) + " assertion(s) FAILED")
		quit(1)
	else:
		print("smoke_contracts: all assertions passed")
		quit(0)


## 手动重建 autoload 单例（-s 模式不自动实例化）。节点名必须与 project.godot
## 的 [autoload] 注册名一致，否则其他脚本里的 Events/GameConfig 标识符在
## 编译期成员解析与运行时访问都会失败。任一装载失败即返回 false。
func _recreate_autoloads() -> bool:
	var ok := true
	for entry in AUTOLOADS:
		var script = load(entry[1])
		if script == null:
			_failures += 1
			print("FAIL: cannot load autoload script " + entry[1])
			ok = false
			continue
		var node = script.new()
		node.name = entry[0]
		root.add_child(node)
		_autoload_nodes.append(node)
	return ok


## 释放手动实例，避免 headless 退出时的泄漏噪音。
func _free_autoloads() -> void:
	for node in _autoload_nodes:
		root.remove_child(node)
		node.free()
	_autoload_nodes.clear()
