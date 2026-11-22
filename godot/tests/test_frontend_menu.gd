## Exercise the native menu controls, not just the service behind them.
extends SceneTree

var _assertions := 0
var _failures := 0
var _original_files := {}


func _init() -> void:
	Engine.max_fps = 60
	call_deferred("_run")


func _assert(condition: bool, label: String) -> void:
	_assertions += 1
	if not condition:
		_failures += 1
	print(("PASS: " if condition else "FAIL: ") + label)


func _run() -> void:
	create_timer(70.0).timeout.connect(func() -> void:
		_restore_files()
		push_error("native frontend menu verification timed out")
		quit(1))
	var config = root.get_node("GameConfig")
	var state = root.get_node("GameState")
	var events = root.get_node("Events")
	var manager = root.get_node_or_null("FrontendManager")
	_assert(manager != null, "the native menu has its real frontend service")
	if manager == null:
		quit(1)
		return
	for path: String in [config.SETTINGS_PATH, config.PROGRESS_PATH]:
		_original_files[path] = FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else null
	state.levels_unlocked = {&"c1m1": true, &"range": true}
	state.levels_completed = {}
	var menu = load(config.MENU_SCENE_PATH).instantiate()
	root.add_child(menu)
	current_scene = menu
	await process_frame
	_assert(menu._screen == &"main_menu", "native menu opens its home screen")
	_assert(menu.get_node("Interface/MainMenu/MenuRow1").disabled, "continue is disabled when there is no real save")
	await _capture("main_menu")
	for screen: StringName in [&"level_select", &"settings", &"credits", &"archive", &"main_menu"]:
		events.menu_screen_changed.emit(screen)
		_assert(menu._screen == screen and menu._screens[screen].visible, "%s is reached through the menu event bus" % screen)
		await _capture(String(screen))
	_assert(manager.show_menu(&"save_load") == OK and menu._screen == &"archive", "the contracted save_load route opens the real empty archive")
	_assert(menu._setting_controls.size() == 11, "the native settings panel exposes all eleven approved settings")
	for key: StringName in config.SETTING_KEYS:
		_assert(menu._setting_controls.has(key) and menu._setting_controls[key].get_meta("setting_key") == key, "%s has a real native input control" % key)
	events.menu_screen_changed.emit(&"settings")
	var fov = menu._setting_controls[&"fov"]
	fov.value = 92.0
	_assert(manager.get_setting(&"fov") == 92.0 and config.setting_fov == 92.0, "the actual FOV slider updates the persisted game setting")
	var invert = menu._setting_controls[&"invert_y"]
	invert.button_pressed = true
	_assert(manager.get_setting(&"invert_y") == true, "the actual inverted Y toggle updates the game setting")
	await _capture("settings_controls")
	menu._select_settings_tab(&"audio")
	await _capture("settings_audio")
	events.menu_screen_changed.emit(&"level_select")
	menu._mission_buttons[&"c1m2"].pressed.emit()
	_assert(menu._selected_level == &"c1m2" and menu._deploy_button.disabled, "the warehouse may be inspected but cannot be deployed while locked")
	menu._mission_buttons[&"range"].pressed.emit()
	_assert(menu._selected_level == &"range" and not menu._deploy_button.disabled, "the real range card enables deployment")
	menu._deploy_button.pressed.emit()
	while manager.is_loading():
		await process_frame
	await process_frame
	_assert(current_scene != null and current_scene.scene_file_path == config.LEVEL_REGISTRY[&"range"]["scene_path"], "pressing the actual deployment button loads the native range")
	_assert(state.current_level == &"range", "the actual deployment button sets the current operation")
	if current_scene != null:
		current_scene.queue_free()
		current_scene = null
	await process_frame
	await process_frame
	_restore_files()
	print("FRONTEND_MENU assertions=", _assertions, " failures=", _failures)
	quit(1 if _failures > 0 else 0)


func _restore_files() -> void:
	for path: String in _original_files:
		var bytes: Variant = _original_files[path]
		if bytes == null:
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		else:
			var file := FileAccess.open(path, FileAccess.WRITE)
			if file != null:
				file.store_buffer(bytes)


func _capture(name: String) -> void:
	if not "--capture" in OS.get_cmdline_user_args():
		return
	# This option runs with the real graphics driver, never the dummy headless driver.
	await create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	var output := ProjectSettings.globalize_path("res://../.kimi-tmp/nov22_native_menu")
	var error := DirAccess.make_dir_recursive_absolute(output)
	if error == OK:
		var screenshot := root.get_texture().get_image()
		error = screenshot.save_png(output.path_join(name + ".png"))
	_assert(error == OK, "native rendering captured %s" % name)
