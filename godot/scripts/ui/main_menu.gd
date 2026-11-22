## MainMenu — 已批准行动终端设计的 Godot 原生版本（W5 UI 域）。
## 关卡与设置仅消费 GameConfig / FrontendManager；部署和子屏路由经 Events。
## Reference canvas 只定义排版，不定义玩法参数；Credits 复用原 title_screen 的完整台账。
extends Control

## 暂停设置复用本界面；默认值保留独立启动菜单的行为。
@export var pause_settings_mode: bool = false

const REFERENCE_SIZE := Vector2(1920, 1080)
const SCREEN_FADE_TIME: float = 0.25
const EMBLEM_PATH: String = "res://assets/branding/edaa_emblem.png"
const TITLE_SCENE = preload("res://scenes/ui/title_screen.tscn")

var _interface: Control
var _background: TextureRect
var _screens: Dictionary = {}
var _focus_order: Dictionary = {}
var _screen: StringName = &"main_menu"
var _selected_level: StringName = &"c1m1"
var _mission_buttons: Dictionary = {}
var _setting_controls: Dictionary = {}
var _setting_outputs: Dictionary = {}
var _settings_groups: Dictionary = {}
var _settings_tab: StringName = &"control"
var _settings_status: Label
var _settings_heading: Label
var _mission_map: TextureRect
var _mission_title: Label
var _mission_english: Label
var _mission_brief: Label
var _mission_area: Label
var _mission_targets: Label
var _mission_response: Label
var _mission_tier: Label
var _mission_code: Label
var _deployment_note: Label
var _deploy_button: Button
var _exit_dialog: ConfirmationDialog
var _click_player: AudioStreamPlayer
var _screen_tween: Tween
var _mono_font: SystemFont


func _ready() -> void:
	if not pause_settings_mode:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build_theme()
	if not pause_settings_mode:
		_build_background()
	_interface = Control.new()
	_interface.name = "Interface"
	_interface.size = REFERENCE_SIZE
	add_child(_interface)
	if not pause_settings_mode:
		_build_header_footer()
	_build_home()
	_build_missions()
	_build_settings()
	_build_credits()
	_build_archive()
	_build_dialogs_audio()
	Events.menu_screen_changed.connect(_on_screen_changed)
	Events.settings_changed.connect(_on_settings_changed)
	Events.level_unlocked.connect(_on_level_unlocked)
	Events.level_deployment_failed.connect(_on_deployment_failed)
	resized.connect(_layout_interface)
	_layout_interface()
	_refresh_settings()
	_refresh_mission()
	_on_screen_changed(&"settings" if pause_settings_mode else &"main_menu")


func _exit_tree() -> void:
	Events.menu_screen_changed.disconnect(_on_screen_changed)
	Events.settings_changed.disconnect(_on_settings_changed)
	Events.level_unlocked.disconnect(_on_level_unlocked)
	Events.level_deployment_failed.disconnect(_on_deployment_failed)


func _build_theme() -> void:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Bahnschrift", "Microsoft YaHei UI", "Microsoft YaHei"])
	_mono_font = SystemFont.new()
	_mono_font.font_names = PackedStringArray(["Consolas", "Courier New"])
	var terminal_theme := Theme.new()
	terminal_theme.default_font = font
	terminal_theme.default_font_size = 20
	terminal_theme.set_color("font_color", "Label", GameConfig.UI_ARCHIVE_TEXT)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		terminal_theme.set_color(state, "Button", GameConfig.UI_ARCHIVE_TEXT)
	terminal_theme.set_color("font_disabled_color", "Button", GameConfig.UI_ARCHIVE_TEXT_DIM)
	terminal_theme.set_stylebox("normal", "Button", _row_style(false))
	terminal_theme.set_stylebox("hover", "Button", _row_style(true))
	terminal_theme.set_stylebox("pressed", "Button", _row_style(true))
	terminal_theme.set_stylebox("disabled", "Button", _row_style(false))
	var focus := _row_style(true)
	focus.border_color = GameConfig.UI_ARCHIVE_ACCENT
	focus.set_border_width_all(1)
	terminal_theme.set_stylebox("focus", "Button", focus)
	var track := StyleBoxFlat.new()
	track.bg_color = GameConfig.UI_ARCHIVE_BORDER
	track.content_margin_top = 2
	track.content_margin_bottom = 2
	terminal_theme.set_stylebox("slider", "HSlider", track)
	var active_track := track.duplicate() as StyleBoxFlat
	active_track.bg_color = GameConfig.UI_ARCHIVE_ACCENT
	terminal_theme.set_stylebox("grabber_area", "HSlider", active_track)
	terminal_theme.set_stylebox("grabber_area_highlight", "HSlider", active_track)
	var knob_gradient := Gradient.new()
	knob_gradient.colors = PackedColorArray([GameConfig.UI_ARCHIVE_ACCENT, GameConfig.UI_ARCHIVE_ACCENT])
	var knob := GradientTexture2D.new()
	knob.gradient = knob_gradient
	knob.width = 8
	knob.height = 18
	terminal_theme.set_icon("grabber", "HSlider", knob)
	terminal_theme.set_icon("grabber_highlight", "HSlider", knob)
	terminal_theme.set_color("button_checked_color", "CheckButton", GameConfig.UI_ARCHIVE_ACCENT)
	terminal_theme.set_color("button_unchecked_color", "CheckButton", GameConfig.UI_ARCHIVE_TEXT_DIM)
	theme = terminal_theme


func _build_background() -> void:
	var base := ColorRect.new()
	base.color = GameConfig.UI_ARCHIVE_BG
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(base)
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_background = TextureRect.new()
	_background.name = "Thunderstorm"
	_background.texture = load(GameConfig.MENU_BACKGROUND_PATH) as Texture2D
	_background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_background)
	_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_background.anchor_left = 0.24
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.24, 0.4, 0.67, 1.0])
	var shade := GameConfig.UI_ARCHIVE_BG
	gradient.colors = PackedColorArray([shade, Color(shade, 0.96), Color(shade, 0.65), Color(shade, 0.08), Color(shade, 0.4)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2.ZERO
	texture.fill_to = Vector2.RIGHT
	var overlay := TextureRect.new()
	overlay.texture = texture
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _layout_interface() -> void:
	var ratio: float = minf(size.x / REFERENCE_SIZE.x, size.y / REFERENCE_SIZE.y)
	_interface.scale = Vector2.ONE * ratio
	_interface.position = (size - REFERENCE_SIZE * ratio) * 0.5


func _build_header_footer() -> void:
	var emblem := TextureRect.new()
	emblem.texture = load(EMBLEM_PATH) as Texture2D
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_put(emblem, _interface, Rect2(102, 33, 62, 62))
	_label(_interface, "E D A A", Rect2(182, 38, 390, 30), 26)
	_label(_interface, "地球防卫与异常歼灭阵线", Rect2(184, 74, 460, 24), 14, GameConfig.UI_ARCHIVE_TEXT_DIM)
	_label(_interface, "行动接入终端", Rect2(1100, 42, 370, 28), 19)
	_label(_interface, "OPERATIONS ACCESS / SNUFFERS–01", Rect2(1100, 77, 390, 24), 12, GameConfig.UI_ARCHIVE_TEXT_DIM, true)
	_label(_interface, "灯塔 · 链路在线", Rect2(1590, 43, 260, 24), 16)
	_label(_interface, "ENCRYPTED CONNECTION", Rect2(1590, 76, 260, 22), 12, GameConfig.UI_ARCHIVE_TEXT_DIM, true)
	_rule(_interface, Rect2(102, 128, 1716, 1))
	_rule(_interface, Rect2(102, 1010, 1716, 1))
	_label(_interface, "IDENTIFY   ◆   ERADICATE   ◆   SILENCE", Rect2(102, 1030, 520, 30), 13, GameConfig.UI_ARCHIVE_TEXT_DIM, true)
	_label(_interface, "↑ ↓ / W S  选择      ENTER  确认      ESC  返回", Rect2(720, 1030, 760, 30), 14, GameConfig.UI_ARCHIVE_TEXT_DIM)
	_label(_interface, "SNUFFERS / EDAA", Rect2(1630, 1030, 250, 30), 13, GameConfig.UI_ARCHIVE_TEXT_DIM, true)


func _build_home() -> void:
	var home := _new_screen(&"main_menu", "MainMenu")
	_label(home, "熄烛–01 / 雷暴", Rect2(103, 217, 500, 30), 17, GameConfig.UI_ARCHIVE_TEXT_DIM)
	var red_line := ColorRect.new()
	red_line.color = GameConfig.UI_ARCHIVE_RED
	_put(red_line, home, Rect2(104, 203, 30, 2))
	_label(home, "熄烛者", Rect2(100, 266, 580, 114), 88)
	_label(home, "S N U F F E R S", Rect2(108, 387, 560, 42), 28)
	_label(home, "识别。歼灭。归于沉寂。", Rect2(108, 447, 530, 30), 17, GameConfig.UI_ARCHIVE_TEXT_DIM)
	var actions: Array = [
		["开始作业", "NEW OPERATION", Callable(self, "_start_new")],
		["继续作业", "CONTINUE / 暂无记录", Callable(self, "_show_archive")],
		["作战简报", "OPERATION BRIEF", Callable(self, "_route").bind(&"level_select")],
		["终端设置", "SETTINGS", Callable(self, "_route").bind(&"settings")],
		["制作与署名", "CREDITS", Callable(self, "_route").bind(&"credits")],
		["断开连接", "EXIT", Callable(self, "_request_exit")],
	]
	for i in actions.size():
		var action: Array = actions[i]
		var row := _button(home, "MenuRow%d" % i, Rect2(102, 510 + i * 74, 484, 74), "", action[2], i == 0)
		_label(row, "%02d" % (i + 1), Rect2(17, 25, 40, 24), 13, GameConfig.UI_ARCHIVE_TEXT_DIM, true)
		_label(row, action[0], Rect2(62, 10, 350, 30), 24)
		_label(row, action[1], Rect2(64, 44, 360, 20), 12, GameConfig.UI_ARCHIVE_TEXT_DIM, true)
		_label(row, "↗" if i == 0 else ("×" if i == 5 else "→"), Rect2(443, 23, 30, 30), 25, GameConfig.UI_ARCHIVE_ACCENT if i == 0 else GameConfig.UI_ARCHIVE_TEXT_DIM)
		if i == 1:
			row.disabled = not FrontendManager.can_continue()
			row.modulate.a = 0.35 if row.disabled else 1.0
		_focus_order[&"main_menu"].append(row)
	var brief := Panel.new()
	var style := _panel_style(Color(GameConfig.UI_ARCHIVE_BG, 0.55))
	style.border_width_left = 1
	brief.add_theme_stylebox_override("panel", style)
	_put(brief, home, Rect2(1474, 622, 342, 329))
	_label(brief, "行动档案 / 01", Rect2(23, 16, 230, 25), 13, GameConfig.UI_ARCHIVE_TEXT_DIM)
	_label(brief, "C1M1", Rect2(24, 64, 300, 50), 38, GameConfig.UI_ARCHIVE_TEXT_DIM)
	_label(brief, "城中村南段", Rect2(24, 119, 300, 40), 28)
	_label(brief, "OLD TOWN SOUTH", Rect2(25, 167, 300, 25), 12, GameConfig.UI_ARCHIVE_TEXT_DIM, true)
	_label(brief, "蓝色威胁  /  三级响应", Rect2(25, 201, 300, 28), 14, GameConfig.THREAT_TIER_COLORS[&"blue"].lightened(0.4))
	_label(brief, "主街与 T 字横街。\n巷弄深处仍在放电。", Rect2(25, 238, 300, 62), 16, GameConfig.UI_ARCHIVE_TEXT_DIM)
	_label(home, "+  熄烛–01 / 雷暴\n     火炬架 · 城区战配置", Rect2(875, 928, 430, 56), 15, GameConfig.UI_ARCHIVE_TEXT_DIM)


func _build_missions() -> void:
	var screen := _new_screen(&"level_select", "LevelSelect")
	_workspace_heading(screen, "OPERATIONS / 03", "作战简报", "选择部署区域")
	for i in GameConfig.LEVEL_ORDER.size():
		var level_id: StringName = GameConfig.LEVEL_ORDER[i]
		var entry: Dictionary = GameConfig.LEVEL_REGISTRY[level_id]
		var card := _button(screen, String(level_id), Rect2(145, 252 + i * 211, 365, 185), "", Callable(self, "_select_level").bind(level_id))
		card.set_meta("level_id", level_id)
		_label(card, "%02d / %s" % [i + 1, str(entry.code).to_upper()], Rect2(25, 18, 310, 28), 15, GameConfig.UI_ARCHIVE_TEXT_DIM, true)
		_label(card, entry.name_cn, Rect2(25, 68, 315, 40), 28)
		_label(card, entry.name_en, Rect2(26, 113, 315, 26), 12, GameConfig.UI_ARCHIVE_TEXT_DIM, true)
		_mission_buttons[level_id] = card
		_focus_order[&"level_select"].append(card)
	_label(screen, "2 个正式区域 + 1 个校准场\n完成城中村南段后解锁仓库区。", Rect2(152, 899, 360, 70), 15, GameConfig.UI_ARCHIVE_TEXT_DIM)
	var detail := Panel.new()
	detail.add_theme_stylebox_override("panel", _panel_style(GameConfig.UI_ARCHIVE_PANEL))
	_put(detail, screen, Rect2(565, 251, 1198, 716))
	_mission_map = TextureRect.new()
	_mission_map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_mission_map.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_mission_map.modulate = Color(GameConfig.UI_HUD_CYAN, 0.7)
	_mission_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_put(_mission_map, detail, Rect2(1, 1, 1196, 323))
	_label(detail, "区域测绘 / 局部预览", Rect2(27, 22, 720, 30), 14, GameConfig.UI_HUD_CYAN)
	_mission_code = _label(detail, "", Rect2(1000, 22, 175, 30), 14, GameConfig.UI_HUD_CYAN, true)
	_label(detail, "N\n↑", Rect2(1113, 65, 54, 64), 21, GameConfig.UI_HUD_CYAN, true)
	_mission_english = _label(detail, "", Rect2(36, 352, 810, 26), 13, GameConfig.UI_ARCHIVE_TEXT_DIM, true)
	_mission_title = _label(detail, "", Rect2(34, 390, 800, 43), 34)
	_mission_tier = _label(detail, "", Rect2(958, 391, 220, 40), 18)
	_mission_brief = _label(detail, "", Rect2(36, 446, 1120, 48), 17, GameConfig.UI_ARCHIVE_TEXT_DIM)
	for i in 3:
		_rule(detail, Rect2(36, 504 + i * 43, 1124, 1))
		_label(detail, ["作业范围", "已知目标", "响应等级"][i], Rect2(36, 510 + i * 43, 140, 32), 16, GameConfig.UI_ARCHIVE_TEXT_DIM)
	_mission_area = _label(detail, "", Rect2(189, 510, 966, 32), 16)
	_mission_targets = _label(detail, "", Rect2(189, 553, 966, 32), 16)
	_mission_response = _label(detail, "", Rect2(189, 596, 966, 32), 16)
	_deployment_note = _label(detail, "", Rect2(36, 652, 730, 34), 15, GameConfig.UI_ARCHIVE_TEXT_DIM)
	_deploy_button = _button(detail, "DeployButton", Rect2(896, 643, 266, 51), "确认部署   ↗", Callable(self, "_deploy_selected"), true)
	_focus_order[&"level_select"].append(_deploy_button)


func _select_level(level_id: StringName) -> void:
	_selected_level = level_id
	_refresh_mission()


func _refresh_mission() -> void:
	var entry: Dictionary = GameConfig.LEVEL_REGISTRY.get(_selected_level, {})
	if entry.is_empty():
		return
	_mission_map.texture = load(entry.preview_map) as Texture2D
	_mission_code.text = str(entry.code).to_upper()
	_mission_title.text = entry.name_cn
	_mission_english.text = entry.name_en
	_mission_brief.text = entry.brief
	_mission_area.text = entry.area
	_mission_targets.text = entry.garrison
	var tier: StringName = entry.threat_tier
	_mission_tier.text = str(GameConfig.THREAT_TIER_NAMES[tier]) + "威胁" if entry.is_official else "实弹训练"
	_mission_tier.modulate = GameConfig.THREAT_TIER_COLORS[tier].lightened(0.4)
	_mission_response.text = _response_name(entry.response_level)
	var unlocked: bool = FrontendManager.is_level_unlocked(_selected_level)
	_deploy_button.disabled = not unlocked
	_deployment_note.text = "行动资料已就绪" if unlocked else "完成城中村南段后授权部署；当前可查阅简报。"
	for id: StringName in _mission_buttons:
		var card: Button = _mission_buttons[id]
		card.add_theme_stylebox_override("normal", _row_style(id == _selected_level))
		card.modulate.a = 1.0 if FrontendManager.is_level_unlocked(id) else 0.65


func _response_name(response: StringName) -> String:
	return {&"none": "无（校准场）", &"four": "四级响应", &"three": "三级响应", &"two": "二级响应", &"one": "一级响应"}.get(response, "未登记")


func _deploy_selected() -> void:
	if not FrontendManager.is_level_unlocked(_selected_level):
		return
	Events.level_selected.emit(_selected_level)


func _start_new() -> void:
	var error: Error = FrontendManager.request_new_operation()
	if error != OK:
		_show_error("无法接入作业区域", error_string(error))


func _build_settings() -> void:
	var screen := _new_screen(&"settings", "Settings")
	_workspace_heading(screen, "CONFIGURATION / 04", "终端设置", "作业参数")
	var controls_tab := _button(screen, "ControlTab", Rect2(146, 252, 321, 70), "01   控制与视图   →", Callable(self, "_select_settings_tab").bind(&"control"), true)
	var audio_tab := _button(screen, "AudioTab", Rect2(146, 335, 321, 70), "02   音频   →", Callable(self, "_select_settings_tab").bind(&"audio"))
	_focus_order[&"settings"].append(controls_tab)
	_focus_order[&"settings"].append(audio_tab)
	_label(screen, "参数改变后即时生效。\n设置自动保存在本机。", Rect2(164, 441, 307, 92), 16, GameConfig.UI_ARCHIVE_TEXT_DIM)
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", _panel_style(GameConfig.UI_ARCHIVE_PANEL))
	_put(panel, screen, Rect2(524, 252, 1238, 689))
	_settings_heading = _label(panel, "控制与视图", Rect2(37, 27, 720, 39), 25)
	_label(panel, "OPERATOR PREFERENCES", Rect2(822, 35, 385, 24), 13, GameConfig.UI_ARCHIVE_TEXT_DIM, true)
	_rule(panel, Rect2(36, 87, 1164, 1))
	for group: StringName in [&"control", &"audio"]:
		var area := Control.new()
		area.name = "ControlParameters" if group == &"control" else "AudioParameters"
		_put(area, panel, Rect2(36, 98, 1165, 510))
		_settings_groups[group] = area
	_add_slider(&"control", &"sensitivity", "鼠标灵敏度", "MOUSE SENSITIVITY", 0, GameConfig.SETTING_SENSITIVITY_MIN, GameConfig.SETTING_SENSITIVITY_MAX, 0.1)
	_add_slider(&"control", &"ads_sensitivity", "开镜灵敏度", "ADS MULTIPLIER", 1, GameConfig.SETTING_ADS_SENSITIVITY_MIN, GameConfig.SETTING_ADS_SENSITIVITY_MAX, 0.05)
	_add_slider(&"control", &"fov", "基础视野", "FIELD OF VIEW", 2, GameConfig.SETTING_FOV_MIN, GameConfig.SETTING_FOV_MAX, 1.0)
	_add_toggle(&"invert_y", "反转 Y 轴", "INVERT VERTICAL AXIS", 3)
	_add_toggle(&"show_minimap", "显示小地图", "MINIMAP", 4)
	_add_toggle(&"show_damage_numbers", "伤害数字", "DAMAGE NUMBERS", 5)
	_add_slider(&"audio", &"vol_master", "主音量", "MASTER", 0, 0.0, 1.0, 0.01)
	_add_slider(&"audio", &"vol_sfx", "音效", "SOUND EFFECTS", 1, 0.0, 1.0, 0.01)
	_add_slider(&"audio", &"vol_loop", "循环音效", "LOOPS", 2, 0.0, 1.0, 0.01)
	_add_slider(&"audio", &"vol_ambient", "环境音", "AMBIENCE", 3, 0.0, 1.0, 0.01)
	_add_slider(&"audio", &"sfx_pitch_jitter", "枪声音高抖动", "PITCH VARIATION", 4, 0.0, 0.3, 0.01)
	_settings_status = _label(panel, "当前参数已载入", Rect2(37, 639, 760, 30), 15, GameConfig.UI_ARCHIVE_TEXT_DIM)
	var reset := _button(panel, "ResetSettings", Rect2(919, 624, 282, 49), "恢复默认值  ↺", Callable(self, "_reset_settings"))
	_focus_order[&"settings"].append(reset)
	_select_settings_tab(&"control")


func _add_slider(group: StringName, key: StringName, caption: String, english: String, index: int, minimum: float, maximum: float, step_value: float) -> void:
	var area: Control = _settings_groups[group]
	_setting_caption(area, caption, english, index)
	var slider := HSlider.new()
	slider.name = String(key).to_pascal_case()
	slider.set_meta("setting_key", key)
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = step_value
	slider.value = float(FrontendManager.get_setting(key))
	_put(slider, area, Rect2(500, index * 82 + 27, 526, 32))
	slider.value_changed.connect(_apply_setting.bind(key))
	_setting_controls[key] = slider
	_setting_outputs[key] = _label(area, "", Rect2(1060, index * 82 + 23, 108, 33), 20, GameConfig.UI_ARCHIVE_ACCENT, true)
	_focus_order[&"settings"].append(slider)


func _add_toggle(key: StringName, caption: String, english: String, index: int) -> void:
	var area: Control = _settings_groups[&"control"]
	_setting_caption(area, caption, english, index)
	var toggle := CheckButton.new()
	toggle.name = String(key).to_pascal_case()
	toggle.set_meta("setting_key", key)
	toggle.button_pressed = bool(FrontendManager.get_setting(key))
	_put(toggle, area, Rect2(956, index * 82 + 19, 82, 43))
	toggle.toggled.connect(_apply_setting.bind(key))
	_setting_controls[key] = toggle
	_setting_outputs[key] = _label(area, "", Rect2(1060, index * 82 + 23, 108, 33), 18, GameConfig.UI_ARCHIVE_ACCENT)
	_focus_order[&"settings"].append(toggle)


func _setting_caption(area: Control, caption: String, english: String, index: int) -> void:
	_label(area, caption, Rect2(0, index * 82 + 12, 480, 32), 21)
	_label(area, english, Rect2(1, index * 82 + 49, 480, 24), 12, GameConfig.UI_ARCHIVE_TEXT_DIM, true)
	_rule(area, Rect2(0, index * 82 + 80, 1165, 1))


func _select_settings_tab(group: StringName) -> void:
	_settings_tab = group
	for key: StringName in _settings_groups:
		(_settings_groups[key] as Control).visible = key == group
	for key: StringName in [&"control", &"audio"]:
		var button: Button = _screens[&"settings"].get_node("ControlTab" if key == &"control" else "AudioTab")
		var style := _row_style(key == group)
		if key == group:
			style.border_width_left = 2
			style.border_color = GameConfig.UI_ARCHIVE_ACCENT
		button.add_theme_stylebox_override("normal", style)
	_settings_heading.text = "控制与视图" if group == &"control" else "音频"
	_update_focus_neighbors(&"settings")


func _apply_setting(value: Variant, key: StringName) -> void:
	var saved: bool = FrontendManager.set_setting(key, value)
	_settings_status.text = "参数已生效并保存" if saved else "参数未应用；本机设置文件保存失败。"
	_refresh_settings()


func _reset_settings() -> void:
	FrontendManager.reset_settings()
	_refresh_settings()
	_settings_status.text = "默认参数已恢复"


func _refresh_settings() -> void:
	for key: StringName in _setting_controls:
		var value: Variant = FrontendManager.get_setting(key)
		var control: Control = _setting_controls[key]
		if control is HSlider:
			(control as HSlider).set_value_no_signal(float(value))
		else:
			(control as CheckButton).set_pressed_no_signal(bool(value))
		var output: Label = _setting_outputs[key]
		if value is bool:
			output.text = "开启" if value else "关闭"
		elif String(key).begins_with("vol_"):
			output.text = "%d%%" % roundi(float(value) * 100.0)
		elif key == &"fov":
			output.text = "%d°" % roundi(float(value))
		else:
			output.text = "%.2f" % float(value)


func _build_credits() -> void:
	var screen := _new_screen(&"credits", "Credits")
	_workspace_heading(screen, "CREDITS / 05", "制作与署名", "档案附录")
	var title: Control = TITLE_SCENE.instantiate() as Control
	var source: RichTextLabel = title.get_node("CreditsPanel/VBox/CreditsText") as RichTextLabel
	var credits := RichTextLabel.new()
	credits.name = "CreditsText"
	credits.bbcode_enabled = source.bbcode_enabled
	credits.text = "熄烛者 · Snuffers\n\n行动终端界面 / Codex\n主菜单背景 / 机主批准的雷暴火炬架标准概念图 v8\n\n" + source.text
	credits.add_theme_font_size_override("normal_font_size", 20)
	credits.add_theme_color_override("default_color", GameConfig.UI_ARCHIVE_TEXT)
	_put(credits, screen, Rect2(148, 264, 1618, 674))
	credits.focus_mode = Control.FOCUS_ALL
	_focus_order[&"credits"].append(credits)
	title.free()
	var archive := _button(screen, "ArchiveLink", Rect2(145, 946, 355, 44), "查阅作业记录  →", Callable(self, "_show_archive"))
	_focus_order[&"credits"].append(archive)


func _build_archive() -> void:
	var screen := _new_screen(&"archive", "Archive")
	_workspace_heading(screen, "ARCHIVE / 02", "作业记录", "归档柜")
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", _panel_style(GameConfig.UI_ARCHIVE_PANEL))
	_put(panel, screen, Rect2(147, 253, 1460, 533))
	_label(panel, "档案索引 / LOCAL RECORDS", Rect2(35, 27, 1310, 37), 17, GameConfig.UI_ARCHIVE_TEXT_DIM, true)
	for i in GameConfig.SAVE_SLOT_COUNT + 1:
		_rule(panel, Rect2(35, 153 + i * 82, 1390, 1))
		_label(panel, "AUTO" if i == 0 else "%02d" % i, Rect2(41, 110 + i * 82, 120, 35), 18, GameConfig.UI_ARCHIVE_ACCENT, true)
		_label(panel, "自动作业记录" if i == 0 else "手动作业记录", Rect2(207, 109 + i * 82, 700, 35), 21)
		_label(panel, "暂无记录" if i == 0 else "空槽", Rect2(1256, 110 + i * 82, 160, 35), 17, GameConfig.UI_ARCHIVE_TEXT_DIM)
	_label(panel, "尚无可恢复的作业记录。", Rect2(40, 467, 1300, 34), 17, GameConfig.UI_ARCHIVE_TEXT_DIM)


func _build_dialogs_audio() -> void:
	_exit_dialog = ConfirmationDialog.new()
	_exit_dialog.title = "断开连接"
	_exit_dialog.dialog_text = "结束本次终端连接并退出游戏？"
	_exit_dialog.ok_button_text = "断开连接"
	_exit_dialog.cancel_button_text = "返回终端"
	_exit_dialog.confirmed.connect(_quit_game)
	add_child(_exit_dialog)
	_click_player = AudioStreamPlayer.new()
	_click_player.stream = load("res://assets/audio/ui_click.mp3") as AudioStream
	_click_player.bus = &"sfx"
	add_child(_click_player)
	_refresh_click_volume()


func _request_exit() -> void:
	_exit_dialog.popup_centered(Vector2i(560, 220))


func _quit_game() -> void:
	get_tree().quit()


func _show_error(caption: String, detail: String) -> void:
	var dialog := AcceptDialog.new()
	dialog.title = caption
	dialog.dialog_text = detail
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered(Vector2i(620, 220))


func _show_archive() -> void:
	_route(&"archive")


func _route(screen: StringName) -> void:
	if pause_settings_mode:
		if screen == &"main_menu":
			Events.pause_settings_closed.emit()
		return
	Events.menu_screen_changed.emit(screen)


func _on_screen_changed(screen: StringName) -> void:
	if pause_settings_mode and screen != &"settings":
		return
	if pause_settings_mode and is_visible_in_tree():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if screen == &"save_load":
		screen = &"archive"
	if not _screens.has(screen):
		return
	_screen = screen
	for key: StringName in _screens:
		(_screens[key] as Control).visible = key == screen
	if _screen_tween != null and _screen_tween.is_valid():
		_screen_tween.kill()
	var active: Control = _screens[screen]
	active.modulate.a = 0.0
	_screen_tween = create_tween()
	_screen_tween.tween_property(active, "modulate:a", 1.0, SCREEN_FADE_TIME)
	if _background != null:
		_background.modulate.a = 0.95 if screen == &"main_menu" else 0.08
	_update_focus_neighbors(screen)
	var controls: Array[Control] = _visible_focus_controls(screen)
	if not controls.is_empty():
		controls[0].grab_focus()


func _on_settings_changed(_key: StringName, _value: Variant) -> void:
	_refresh_settings()
	_refresh_click_volume()


func _on_level_unlocked(_level_id: StringName) -> void:
	_refresh_mission()


func _on_deployment_failed(_level_id: StringName, error: Error) -> void:
	if pause_settings_mode or not is_visible_in_tree():
		return
	_show_error("无法接入作业区域", error_string(error))


func _refresh_click_volume() -> void:
	if _click_player == null:
		return
	# 菜单也建立战斗同名总线；总控只在 Master 上乘算一次。
	for bus_name: StringName in [&"Master", &"sfx"]:
		var index: int = AudioServer.get_bus_index(bus_name)
		if index < 0:
			AudioServer.add_bus()
			index = AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, bus_name)
			AudioServer.set_bus_send(index, &"Master")
		var key: StringName = &"vol_master" if bus_name == &"Master" else &"vol_sfx"
		var volume: float = float(FrontendManager.get_setting(key))
		AudioServer.set_bus_mute(index, volume <= 0.0)
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(volume, 0.00001)))


func _play_click() -> void:
	if _click_player != null:
		_click_player.play()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if _exit_dialog != null and _exit_dialog.visible:
		return
	match event.keycode:
		KEY_ESCAPE:
			if pause_settings_mode:
				Events.pause_settings_closed.emit()
			elif _screen != &"main_menu":
				_route(&"main_menu")
			else:
				_request_exit()
			get_viewport().set_input_as_handled()
		KEY_W, KEY_S:
			_move_focus(-1 if event.keycode == KEY_W else 1)
			get_viewport().set_input_as_handled()


func _move_focus(direction: int) -> void:
	var controls: Array[Control] = _visible_focus_controls(_screen)
	if controls.is_empty():
		return
	var current: Control = get_viewport().gui_get_focus_owner()
	var index: int = controls.find(current)
	controls[posmod(index + direction, controls.size())].grab_focus()


func _update_focus_neighbors(screen: StringName) -> void:
	var controls: Array[Control] = _visible_focus_controls(screen)
	for i in controls.size():
		var previous: Control = controls[posmod(i - 1, controls.size())]
		var next: Control = controls[(i + 1) % controls.size()]
		controls[i].focus_neighbor_top = controls[i].get_path_to(previous)
		controls[i].focus_neighbor_bottom = controls[i].get_path_to(next)
		controls[i].focus_previous = controls[i].get_path_to(previous)
		controls[i].focus_next = controls[i].get_path_to(next)


func _visible_focus_controls(screen: StringName) -> Array[Control]:
	var controls: Array[Control] = []
	for control: Control in _focus_order.get(screen, []):
		if control.is_visible_in_tree() and not (control is BaseButton and control.disabled):
			controls.append(control)
	return controls


func _new_screen(key: StringName, node_name: String) -> Control:
	var screen := Control.new()
	screen.name = node_name
	screen.size = REFERENCE_SIZE
	_interface.add_child(screen)
	_screens[key] = screen
	_focus_order[key] = []
	return screen


func _workspace_heading(screen: Control, english: String, heading: String, caption: String) -> void:
	_label(screen, english, Rect2(148, 169, 1030, 25), 14, GameConfig.UI_ARCHIVE_TEXT_DIM, true)
	_label(screen, heading, Rect2(145, 203, 450, 49), 36)
	_label(screen, caption, Rect2(455, 221, 640, 27), 16, GameConfig.UI_ARCHIVE_TEXT_DIM)
	var back := _button(screen, "BackButton", Rect2(1500, 204, 265, 42), "← 返回暂停菜单" if pause_settings_mode else "← 返回主菜单", Callable(self, "_route").bind(&"main_menu"))
	for key: StringName in _screens:
		if _screens[key] == screen:
			_focus_order[key].append(back)
			break


func _put(node: Control, parent: Node, rect: Rect2) -> void:
	parent.add_child(node)
	node.position = rect.position
	node.size = rect.size


func _label(parent: Node, caption: String, rect: Rect2, font_size: int, color: Color = GameConfig.UI_ARCHIVE_TEXT, mono: bool = false) -> Label:
	var label := Label.new()
	label.text = caption
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if mono:
		label.add_theme_font_override("font", _mono_font)
	_put(label, parent, rect)
	return label


func _button(parent: Node, node_name: String, rect: Rect2, caption: String, action: Callable, primary: bool = false) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = caption
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", 20)
	if primary:
		var style := _row_style(true)
		style.border_width_left = 2
		style.border_color = GameConfig.UI_ARCHIVE_ACCENT
		button.add_theme_stylebox_override("normal", style)
	button.pressed.connect(_play_click)
	button.pressed.connect(action)
	_put(button, parent, rect)
	return button


func _row_style(selected: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(GameConfig.UI_ARCHIVE_ACCENT, 0.1) if selected else Color(GameConfig.UI_ARCHIVE_PANEL, 0.0)
	style.border_color = GameConfig.UI_ARCHIVE_BORDER
	style.border_width_bottom = 1
	style.content_margin_left = 16
	style.content_margin_right = 16
	return style


func _panel_style(background: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = GameConfig.UI_ARCHIVE_BORDER
	style.set_border_width_all(1)
	return style


func _rule(parent: Node, rect: Rect2) -> void:
	var rule := ColorRect.new()
	rule.color = GameConfig.UI_ARCHIVE_BORDER
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_put(rule, parent, rect)
