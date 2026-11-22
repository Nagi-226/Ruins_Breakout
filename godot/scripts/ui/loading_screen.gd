## LoadingScreen — 真实资源/场景加载的显示层，生命周期由 FrontendManager 管理。
## 只展示 Events 进度；不以计时器补进度，也不自行撤去场景就绪前的遮罩。
extends CanvasLayer

var _level_id: StringName = &""
var _progress: float = 0.0
var _bar: ProgressBar
var _progress_label: Label
var _phase_label: Label
var _level_label: Label
var _level_english: Label

@onready var _root: Control = $Root


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = GameConfig.LOADING_CANVAS_LAYER
	_build_interface()
	Events.operation_loading_started.connect(_on_loading_started)
	Events.operation_loading_progress.connect(_on_loading_progress)
	Events.operation_loading_finished.connect(_on_loading_finished)
	Events.operation_loading_failed.connect(_on_loading_failed)


func _exit_tree() -> void:
	Events.operation_loading_started.disconnect(_on_loading_started)
	Events.operation_loading_progress.disconnect(_on_loading_progress)
	Events.operation_loading_finished.disconnect(_on_loading_finished)
	Events.operation_loading_failed.disconnect(_on_loading_failed)


func _build_interface() -> void:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Bahnschrift", "Microsoft YaHei UI", "Microsoft YaHei"])
	var terminal_theme := Theme.new()
	terminal_theme.default_font = font
	terminal_theme.default_font_size = 20
	terminal_theme.set_color("font_color", "Label", GameConfig.UI_ARCHIVE_TEXT)
	_root.theme = terminal_theme
	var background := TextureRect.new()
	background.name = "Thunderstorm"
	background.texture = load(GameConfig.MENU_BACKGROUND_PATH) as Texture2D
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(GameConfig.UI_ARCHIVE_BG, 0.38)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := Panel.new()
	panel.name = "BriefPanel"
	var style := StyleBoxFlat.new()
	style.bg_color = Color(GameConfig.UI_ARCHIVE_BG, 0.92)
	style.border_color = GameConfig.UI_ARCHIVE_BORDER
	style.border_width_top = 1
	panel.add_theme_stylebox_override("panel", style)
	_root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_top = -270.0
	_label("AccessLabel", "行动接入 / OPERATIONS ACCESS", Rect2(52, 20, 700, 28), 16, GameConfig.UI_ARCHIVE_TEXT_DIM)
	_level_label = _label("LevelLabel", "正在接入作业区域", Rect2(50, 57, 1260, 48), 32, GameConfig.UI_ARCHIVE_TEXT)
	_level_english = _label("LevelEnglish", "", Rect2(52, 110, 1260, 26), 15, GameConfig.UI_ARCHIVE_TEXT_DIM)
	_bar = ProgressBar.new()
	_bar.name = "ProgressBar"
	_bar.min_value = 0.0
	_bar.max_value = 100.0
	_bar.show_percentage = false
	var track := StyleBoxFlat.new()
	track.bg_color = GameConfig.UI_ARCHIVE_BORDER
	var fill := StyleBoxFlat.new()
	fill.bg_color = GameConfig.UI_ARCHIVE_ACCENT
	_bar.add_theme_stylebox_override("background", track)
	_bar.add_theme_stylebox_override("fill", fill)
	_root.add_child(_bar)
	_bar.anchor_left = 0.03
	_bar.anchor_right = 0.97
	_bar.anchor_top = 1.0
	_bar.anchor_bottom = 1.0
	_bar.offset_top = -106.0
	_bar.offset_bottom = -98.0
	_phase_label = _label("PhaseLabel", "载入关卡资源", Rect2(52, 191, 1100, 35), 18, GameConfig.UI_ARCHIVE_TEXT_DIM)
	_progress_label = Label.new()
	_progress_label.name = "ProgressLabel"
	_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_progress_label.add_theme_color_override("font_color", GameConfig.UI_ARCHIVE_ACCENT)
	_progress_label.add_theme_font_size_override("font_size", 24)
	_root.add_child(_progress_label)
	_progress_label.anchor_left = 1.0
	_progress_label.anchor_right = 1.0
	_progress_label.anchor_top = 1.0
	_progress_label.anchor_bottom = 1.0
	_progress_label.offset_left = -180.0
	_progress_label.offset_right = -52.0
	_progress_label.offset_top = -78.0
	_progress_label.offset_bottom = -35.0
	_progress_label.text = "0%"
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	visible = true


func _label(node_name: String, caption: String, rect: Rect2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = caption
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	_root.add_child(label)
	label.anchor_top = 1.0
	label.anchor_bottom = 1.0
	label.offset_left = rect.position.x
	label.offset_right = rect.end.x
	label.offset_top = rect.position.y - 270.0
	label.offset_bottom = rect.end.y - 270.0
	return label


func _on_loading_started(level_id: StringName) -> void:
	_level_id = level_id
	_progress = 0.0
	_bar.value = 0.0
	_progress_label.text = "0%"
	_phase_label.text = "载入关卡资源"
	var entry: Dictionary = GameConfig.LEVEL_REGISTRY.get(level_id, {})
	_level_label.text = "%s / %s" % [str(entry.get("code", level_id)).to_upper(), entry.get("name_cn", "作业区域")]
	_level_english.text = entry.get("name_en", "")
	visible = true


func _on_loading_progress(level_id: StringName, progress: float, phase: StringName) -> void:
	if level_id != _level_id or not is_finite(progress):
		return
	_progress = clampf(maxf(_progress, progress), 0.0, 1.0)
	_bar.value = _progress * 100.0
	_progress_label.text = "%d%%" % floori(_bar.value)
	_phase_label.text = {&"resources": "载入关卡资源", &"scene": "建立作业场景", &"ready": "确认作业区域就绪"}.get(phase, "载入关卡资源")


func _on_loading_finished(level_id: StringName) -> void:
	if level_id != _level_id:
		return
	_progress = 1.0
	_bar.value = 100.0
	_progress_label.text = "100%"
	_phase_label.text = "作业区域已就绪"


func _on_loading_failed(level_id: StringName, error: Error) -> void:
	if level_id == _level_id:
		_phase_label.text = "区域接入失败 / " + error_string(error)
