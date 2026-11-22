## PauseMenu — 游戏中的居中暂停菜单；只展示与发事件，不接管游戏暂停所有权。
## 设置复用 MainMenu 的 pause_settings_mode，保留真实11项参数消费。
extends CanvasLayer

var _panel: Panel
var _settings_menu: Control
var _buttons: Array[Button] = []
var _confirm: ConfirmationDialog
var _confirm_action: StringName = &""

@onready var _root: Control = $Root


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = GameConfig.PAUSE_CANVAS_LAYER
	_build_interface()
	Events.game_pause_changed.connect(_on_pause_changed)
	Events.pause_settings_closed.connect(_close_settings)
	_on_pause_changed(FrontendManager.is_operation_paused())


func _exit_tree() -> void:
	Events.game_pause_changed.disconnect(_on_pause_changed)
	Events.pause_settings_closed.disconnect(_close_settings)


func _build_interface() -> void:
	var shade := ColorRect.new()
	shade.color = Color(GameConfig.UI_ARCHIVE_BG, 0.72)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = Panel.new()
	_panel.name = "Panel"
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = GameConfig.UI_ARCHIVE_PANEL
	panel_style.border_color = GameConfig.UI_ARCHIVE_BORDER
	panel_style.set_border_width_all(1)
	_panel.add_theme_stylebox_override("panel", panel_style)
	_root.add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_panel.offset_left = -300.0
	_panel.offset_right = 300.0
	_panel.offset_top = -285.0
	_panel.offset_bottom = 285.0
	var heading := Label.new()
	heading.text = "作业暂停"
	heading.add_theme_font_size_override("font_size", 32)
	heading.add_theme_color_override("font_color", GameConfig.UI_ARCHIVE_TEXT)
	_panel.add_child(heading)
	heading.position = Vector2(35, 32)
	heading.size = Vector2(530, 47)
	var subheading := Label.new()
	subheading.text = "OPERATION PAUSED"
	subheading.add_theme_font_size_override("font_size", 15)
	subheading.add_theme_color_override("font_color", GameConfig.UI_ARCHIVE_TEXT_DIM)
	_panel.add_child(subheading)
	subheading.position = Vector2(37, 86)
	subheading.size = Vector2(530, 30)
	var entries: Array = [
		["ResumeButton", "继续作业   /   RESUME", Callable(self, "_resume")],
		["SettingsButton", "终端设置   /   SETTINGS", Callable(self, "_show_settings")],
		["MainMenuButton", "返回主菜单", Callable(self, "_request_confirm").bind(&"menu")],
		["QuitButton", "退出游戏", Callable(self, "_request_confirm").bind(&"quit")],
	]
	for i in entries.size():
		var entry: Array = entries[i]
		var button := Button.new()
		button.name = entry[0]
		button.text = entry[1]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_font_size_override("font_size", 23)
		button.pressed.connect(entry[2])
		_panel.add_child(button)
		button.position = Vector2(34, 157 + i * 78)
		button.size = Vector2(532, 65)
		_buttons.append(button)
	for i in _buttons.size():
		var previous: Button = _buttons[posmod(i - 1, _buttons.size())]
		var next: Button = _buttons[(i + 1) % _buttons.size()]
		_buttons[i].focus_neighbor_top = _buttons[i].get_path_to(previous)
		_buttons[i].focus_neighbor_bottom = _buttons[i].get_path_to(next)
		_buttons[i].focus_previous = _buttons[i].get_path_to(previous)
		_buttons[i].focus_next = _buttons[i].get_path_to(next)
	var hint := Label.new()
	hint.text = "ESC  继续作业     ↑ ↓ / W S  选择     ENTER  确认"
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", GameConfig.UI_ARCHIVE_TEXT_DIM)
	_panel.add_child(hint)
	hint.position = Vector2(37, 509)
	hint.size = Vector2(531, 31)
	var menu_scene := load(GameConfig.MENU_SCENE_PATH) as PackedScene
	if menu_scene != null and menu_scene.can_instantiate():
		_settings_menu = menu_scene.instantiate() as Control
		_settings_menu.name = "SettingsMenu"
		_settings_menu.set("pause_settings_mode", true)
		_settings_menu.visible = false
		_root.add_child(_settings_menu)
		_settings_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_root.theme = _settings_menu.theme
	else:
		_buttons[1].disabled = true
		push_error("PauseMenu: 设置界面加载失败")
	_confirm = ConfirmationDialog.new()
	_confirm.name = "ConfirmPopup"
	_confirm.theme = _root.theme
	_confirm.confirmed.connect(_confirm_selected)
	_confirm.canceled.connect(_confirm_cancelled)
	add_child(_confirm)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP


func _on_pause_changed(paused: bool) -> void:
	visible = paused and FrontendManager.is_operation_paused()
	if _settings_menu != null:
		_settings_menu.hide()
	_panel.show()
	_confirm.hide()
	_confirm_action = &""
	if visible:
		_buttons[0].grab_focus()


func _resume() -> void:
	Events.game_resume_requested.emit()


func _show_settings() -> void:
	if _settings_menu == null:
		return
	_panel.hide()
	_settings_menu.show()
	Events.menu_screen_changed.emit(&"settings")


func _close_settings() -> void:
	if not visible or _settings_menu == null:
		return
	_settings_menu.hide()
	_panel.show()
	_buttons[1].grab_focus()


func _request_confirm(action: StringName) -> void:
	_confirm_action = action
	_confirm.title = "返回主菜单" if action == &"menu" else "退出游戏"
	_confirm.dialog_text = "当前未完成作业不会保留。\n确认返回主菜单？" if action == &"menu" else "当前未完成作业不会保留。\n确认退出游戏？"
	_confirm.ok_button_text = "返回主菜单" if action == &"menu" else "退出游戏"
	_confirm.cancel_button_text = "继续留在作业中"
	_confirm.popup_centered(Vector2i(620, 250))


func _confirm_selected() -> void:
	var action: StringName = _confirm_action
	_confirm_action = &""
	if action == &"menu":
		Events.game_menu_requested.emit()
	elif action == &"quit":
		Events.game_quit_requested.emit()


func _confirm_cancelled() -> void:
	var index: int = 2 if _confirm_action == &"menu" else 3
	_confirm_action = &""
	if visible:
		_buttons[index].grab_focus()


func _input(event: InputEvent) -> void:
	if not visible or (_settings_menu != null and _settings_menu.visible) or _confirm.visible:
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_ESCAPE:
			_resume()
			get_viewport().set_input_as_handled()
		KEY_W, KEY_S:
			var index: int = _buttons.find(get_viewport().gui_get_focus_owner())
			var direction: int = -1 if event.keycode == KEY_W else 1
			_buttons[posmod(index + direction, _buttons.size())].grab_focus()
			get_viewport().set_input_as_handled()
