## FrontendManager — native menu routing, settings and level-only progress.
## Gameplay snapshots are deliberately outside this service's persistence scope.
extends Node

const SETTING_PROPERTIES: Dictionary = {
	&"sensitivity": &"view_sensitivity", &"ads_sensitivity": &"setting_ads_sensitivity",
	&"invert_y": &"setting_invert_y", &"fov": &"setting_fov",
	&"show_minimap": &"setting_show_minimap", &"show_damage_numbers": &"setting_show_damage_numbers",
	&"vol_master": &"setting_vol_master", &"vol_sfx": &"setting_vol_sfx",
	&"vol_loop": &"setting_vol_loop", &"vol_ambient": &"setting_vol_ambient",
	&"sfx_pitch_jitter": &"setting_sfx_pitch_jitter",
}

var _last_scene_path := ""
var _pending_menu_screen: StringName = &""
var _loading := false
var _loading_progress := 0.0
var _loading_scene_deployment := false
var _loading_mouse_mode := Input.MOUSE_MODE_VISIBLE
var _loading_screen: CanvasLayer
var _pause_menu: CanvasLayer
var _operation_paused := false
var _pause_mouse_mode := Input.MOUSE_MODE_CAPTURED


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var settings_error := load_settings()
	if settings_error != OK and settings_error != ERR_FILE_NOT_FOUND:
		push_warning("FrontendManager: settings could not be loaded (%d)" % settings_error)
	var progress_error := load_progress()
	if progress_error != OK and progress_error != ERR_FILE_NOT_FOUND:
		push_warning("FrontendManager: progress could not be loaded (%d)" % progress_error)
	get_tree().scene_changed.connect(_on_scene_changed)
	Events.mission_completed.connect(_on_mission_completed)
	Events.level_selected.connect(_on_level_selected)
	Events.game_pause_requested.connect(pause_operation)
	Events.game_resume_requested.connect(resume_operation)
	Events.game_menu_requested.connect(return_to_menu)
	Events.game_quit_requested.connect(_on_quit_requested)
	_loading_screen = _create_overlay(GameConfig.LOADING_SCREEN_SCENE_PATH)
	_pause_menu = _create_overlay(GameConfig.PAUSE_MENU_SCENE_PATH)


func _exit_tree() -> void:
	if get_tree().scene_changed.is_connected(_on_scene_changed):
		get_tree().scene_changed.disconnect(_on_scene_changed)
	if Events.mission_completed.is_connected(_on_mission_completed):
		Events.mission_completed.disconnect(_on_mission_completed)
	if Events.level_selected.is_connected(_on_level_selected):
		Events.level_selected.disconnect(_on_level_selected)
	Events.game_pause_requested.disconnect(pause_operation)
	Events.game_resume_requested.disconnect(resume_operation)
	Events.game_menu_requested.disconnect(return_to_menu)
	Events.game_quit_requested.disconnect(_on_quit_requested)


func _create_overlay(path: String) -> CanvasLayer:
	var packed := load(path) as PackedScene
	if packed == null or not packed.can_instantiate():
		push_error("FrontendManager: overlay could not be loaded: " + path)
		return null
	var overlay := packed.instantiate() as CanvasLayer
	if overlay == null:
		push_error("FrontendManager: overlay must be a CanvasLayer: " + path)
		return null
	add_child(overlay)
	overlay.hide()
	return overlay


func request_new_operation() -> Error:
	return request_operation(GameConfig.LEVELS_INITIAL_UNLOCKED[0], true)


func request_operation(id: StringName, new_campaign: bool = false) -> Error:
	if _loading or get_tree().paused:
		return ERR_BUSY
	if not GameConfig.LEVEL_REGISTRY.has(id):
		return ERR_INVALID_PARAMETER
	if not is_level_unlocked(id):
		return ERR_UNAUTHORIZED
	var path: String = GameConfig.LEVEL_REGISTRY[id]["scene_path"]
	if not ResourceLoader.exists(path):
		return ERR_FILE_NOT_FOUND
	if _loading_screen == null:
		return ERR_UNAVAILABLE
	_loading = true
	_loading_progress = 0.0
	_loading_mouse_mode = Input.mouse_mode
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_loading_screen.show()
	Events.operation_loading_started.emit(id)
	_load_operation.call_deferred(id, path, new_campaign)
	return OK


func is_loading() -> bool:
	return _loading


func _load_operation(id: StringName, path: String, new_campaign: bool) -> void:
	# Even cached resources must wait until the loading screen has been drawn.
	await _await_display_frame()
	var error := ResourceLoader.load_threaded_request(path, "PackedScene")
	if error != OK:
		_fail_loading(id, error)
		return
	var deadline := Time.get_ticks_msec() + int(GameConfig.LOADING_TIMEOUT_SECONDS * 1000.0)
	var packed: PackedScene
	while true:
		var progress: Array = []
		var status := ResourceLoader.load_threaded_get_status(path, progress)
		if not progress.is_empty():
			_publish_loading_progress(id, float(progress[0]) * GameConfig.LOADING_RESOURCE_PROGRESS_MAX, &"resources")
		match status:
			ResourceLoader.THREAD_LOAD_LOADED:
				# Only terminal LOADED/FAILED requests can be collected without waiting.
				packed = ResourceLoader.load_threaded_get(path) as PackedScene
				break
			ResourceLoader.THREAD_LOAD_FAILED:
				ResourceLoader.load_threaded_get(path) # Release the failed request's load token.
				_fail_loading(id, ERR_FILE_CORRUPT)
				return
			ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				_fail_loading(id, ERR_FILE_NOT_FOUND)
				return
		if Time.get_ticks_msec() >= deadline:
			_fail_loading(id, ERR_TIMEOUT)
			return
		await get_tree().process_frame
	if packed == null or not packed.can_instantiate():
		_fail_loading(id, ERR_FILE_CORRUPT)
		return
	_publish_loading_progress(id, GameConfig.LOADING_RESOURCE_PROGRESS_MAX, &"scene")
	await _await_display_frame()
	_loading_scene_deployment = true
	error = start_operation(id, new_campaign)
	_loading_scene_deployment = false
	# The synchronous API unpauses before replacing the scene. Retain loading ownership.
	get_tree().paused = true
	if error != OK:
		_fail_loading(id, error)
		return
	await get_tree().scene_changed
	await _await_display_frame()
	_publish_loading_progress(id, 1.0, &"ready")
	# A real full-bar frame is visible before input or physics can resume.
	await _await_display_frame()
	_loading_screen.hide()
	_loading = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Events.operation_loading_finished.emit(id)


func _await_display_frame() -> void:
	await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw


func _publish_loading_progress(id: StringName, progress: float, phase: StringName) -> void:
	_loading_progress = clampf(maxf(_loading_progress, progress), 0.0, 1.0)
	Events.operation_loading_progress.emit(id, _loading_progress, phase)


func _fail_loading(id: StringName, error: Error) -> void:
	_loading = false
	_loading_screen.hide()
	get_tree().paused = false
	Input.mouse_mode = _loading_mouse_mode
	Events.operation_loading_failed.emit(id, error)
	Events.level_deployment_failed.emit(id, error)


func pause_operation() -> bool:
	if _loading or _operation_paused or get_tree().paused or _pause_menu == null:
		return false
	var scene := get_tree().current_scene
	if scene == null or scene.scene_file_path == GameConfig.MENU_SCENE_PATH:
		return false
	if GameState.mission_phase in [GameState.MissionPhase.COMPLETED, GameState.MissionPhase.GAME_OVER]:
		return false
	if not GameConfig.LEVEL_REGISTRY.has(GameState.current_level) \
			or scene.scene_file_path != GameConfig.LEVEL_REGISTRY[GameState.current_level]["scene_path"]:
		return false
	_pause_mouse_mode = Input.mouse_mode
	GameState.is_aiming = false
	Events.player_aim_changed.emit(false)
	Events.gameplay_input_cancelled.emit()
	_operation_paused = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Events.game_pause_changed.emit(true)
	return true


func resume_operation() -> void:
	if not _operation_paused or _loading:
		return
	_operation_paused = false
	get_tree().paused = false
	Input.mouse_mode = _pause_mouse_mode
	Events.game_pause_changed.emit(false)


func is_operation_paused() -> bool:
	return _operation_paused


func _input(event: InputEvent) -> void:
	if _loading:
		get_viewport().set_input_as_handled()
		return
	if _operation_paused:
		return # The pause panel and its settings/confirmation own paused input.
	if event is InputEventKey and event.pressed and not event.echo \
			and event.keycode == KEY_ESCAPE and pause_operation():
		get_viewport().set_input_as_handled()


func _on_quit_requested() -> void:
	if _operation_paused and not _loading:
		get_tree().quit()


func get_setting(key: StringName) -> Variant:
	if not SETTING_PROPERTIES.has(key):
		return null
	return GameConfig.get(SETTING_PROPERTIES[key])


func set_setting(key: StringName, value: Variant) -> bool:
	var normalised: Variant = _normalise_setting(key, value)
	if normalised == null:
		return false
	var old_value: Variant = get_setting(key)
	GameConfig.set(SETTING_PROPERTIES[key], normalised)
	var error := save_settings()
	if error != OK:
		GameConfig.set(SETTING_PROPERTIES[key], old_value)
		push_warning("FrontendManager: setting could not be saved (%d)" % error)
		return false
	Events.settings_changed.emit(key, normalised)
	return true


func reset_settings() -> void:
	var defaults := _default_settings()
	for key: StringName in GameConfig.SETTING_KEYS:
		GameConfig.set(SETTING_PROPERTIES[key], defaults[key])
	for key: StringName in GameConfig.SETTING_KEYS:
		Events.settings_changed.emit(key, defaults[key])
	var error := save_settings()
	if error != OK:
		push_warning("FrontendManager: default settings could not be saved (%d)" % error)


func load_settings(path: String = "") -> Error:
	if path.is_empty():
		path = GameConfig.SETTINGS_PATH
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return FileAccess.get_open_error()
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK:
		return ERR_FILE_CORRUPT
	var parsed: Variant = json.data
	if not parsed is Dictionary:
		return ERR_FILE_CORRUPT
	var selected := {}
	for raw_key: Variant in parsed:
		if not raw_key is String:
			return ERR_FILE_CORRUPT
		var key := StringName(raw_key)
		var value: Variant = _normalise_setting(key, parsed[raw_key])
		if value == null:
			return ERR_FILE_CORRUPT
		selected[key] = value
	# Validate the whole document before applying any setting.
	for key: StringName in selected:
		GameConfig.set(SETTING_PROPERTIES[key], selected[key])
	for key: StringName in selected:
		Events.settings_changed.emit(key, selected[key])
	return OK


func save_settings(path: String = "") -> Error:
	if path.is_empty():
		path = GameConfig.SETTINGS_PATH
	var selected := {}
	for key: StringName in GameConfig.SETTING_KEYS:
		selected[String(key)] = get_setting(key)
	return _write_json(path, selected)


func is_level_unlocked(id: StringName) -> bool:
	return GameConfig.LEVEL_REGISTRY.has(id) and bool(GameState.levels_unlocked.get(id, false))


func start_new_operation() -> Error:
	return start_operation(GameConfig.LEVELS_INITIAL_UNLOCKED[0], true)


func start_operation(id: StringName, new_campaign: bool = false) -> Error:
	if _loading and not _loading_scene_deployment:
		return ERR_BUSY
	if not GameConfig.LEVEL_REGISTRY.has(id):
		return ERR_INVALID_PARAMETER
	if not is_level_unlocked(id):
		return ERR_UNAUTHORIZED
	var path: String = GameConfig.LEVEL_REGISTRY[id]["scene_path"]
	if not ResourceLoader.exists(path):
		return ERR_FILE_NOT_FOUND
	var packed := load(path) as PackedScene
	if packed == null or not packed.can_instantiate():
		return ERR_FILE_CORRUPT
	# All guards run before touching the current operation.
	if new_campaign:
		GameState.levels_unlocked.clear()
		GameState.levels_completed.clear()
	GameState.reset()
	GameState.gate_key_have = false
	GameState.mission_points.clear()
	SceneLink.arrive_anchor = ""
	SceneLink._immune_until = 0
	SceneLink.enemy_snapshots.clear()
	SceneLink.pickup_snapshots.clear()
	GameState.current_level = id
	_last_scene_path = "" # A fresh deployment is not a SceneLink progression event.
	resume_operation()
	get_tree().paused = false
	var error := get_tree().change_scene_to_packed(packed)
	if error != OK:
		return error
	if new_campaign:
		var save_error := save_progress()
		if save_error != OK:
			push_warning("FrontendManager: new operation progress could not be saved (%d)" % save_error)
	return OK


func show_menu(screen: StringName = &"main_menu") -> Error:
	if _loading:
		return ERR_BUSY
	if not ResourceLoader.exists(GameConfig.MENU_SCENE_PATH):
		return ERR_FILE_NOT_FOUND
	resume_operation()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var scene := get_tree().current_scene
	if scene != null and scene.scene_file_path == GameConfig.MENU_SCENE_PATH:
		Events.menu_screen_changed.emit(screen)
		return OK
	_pending_menu_screen = screen
	var error := get_tree().change_scene_to_file(GameConfig.MENU_SCENE_PATH)
	if error != OK:
		_pending_menu_screen = &""
	return error


func return_to_menu() -> void:
	var error := show_menu()
	if error != OK:
		push_warning("FrontendManager: menu could not be opened (%d)" % error)


func can_continue() -> bool:
	return false


func get_records() -> Array:
	return []


func load_progress(path: String = "") -> Error:
	if path.is_empty():
		path = GameConfig.PROGRESS_PATH
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return FileAccess.get_open_error()
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK:
		return ERR_FILE_CORRUPT
	var parsed: Variant = json.data
	if not parsed is Dictionary or parsed.get("version") != GameConfig.SAVE_FORMAT_VERSION:
		return ERR_FILE_CORRUPT
	var unlocked: Variant = _validate_level_set(parsed.get("levels_unlocked"))
	var completed: Variant = _validate_level_set(parsed.get("levels_completed"))
	if unlocked == null or completed == null:
		return ERR_FILE_CORRUPT
	for id: StringName in GameConfig.LEVELS_INITIAL_UNLOCKED:
		unlocked[id] = true
	for id: StringName in completed:
		if not GameConfig.LEVEL_REGISTRY[id]["is_official"]:
			return ERR_FILE_CORRUPT
		unlocked[id] = true
	GameState.levels_unlocked = unlocked
	GameState.levels_completed = completed
	return OK


func save_progress(path: String = "") -> Error:
	if path.is_empty():
		path = GameConfig.PROGRESS_PATH
	return _write_json(path, {
		"version": GameConfig.SAVE_FORMAT_VERSION,
		"levels_unlocked": GameState.levels_unlocked,
		"levels_completed": GameState.levels_completed,
	})


func _on_scene_changed() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var path := scene.scene_file_path
	var previous_path := _last_scene_path
	_last_scene_path = path
	if path == GameConfig.MENU_SCENE_PATH and _pending_menu_screen != &"":
		var screen := _pending_menu_screen
		_pending_menu_screen = &""
		Events.menu_screen_changed.emit(screen)
	var first_path: String = GameConfig.LEVEL_REGISTRY[&"c1m1"]["scene_path"]
	var second_path: String = GameConfig.LEVEL_REGISTRY[&"c1m2"]["scene_path"]
	if previous_path == first_path and path == second_path:
		_record_completion(&"c1m1")
	for id: StringName in GameConfig.LEVEL_ORDER:
		if GameConfig.LEVEL_REGISTRY[id]["scene_path"] == path:
			GameState.current_level = id
			return


func _on_mission_completed() -> void:
	_record_completion(GameState.current_level)


func _on_level_selected(id: StringName) -> void:
	var error := request_operation(id)
	if error != OK:
		Events.level_deployment_failed.emit(id, error)


func _record_completion(id: StringName) -> void:
	if not GameConfig.LEVEL_REGISTRY.has(id) or not GameConfig.LEVEL_REGISTRY[id]["is_official"]:
		return
	GameState.levels_completed[id] = true
	if id == &"c1m1" and not is_level_unlocked(&"c1m2"):
		GameState.levels_unlocked[&"c1m2"] = true
		Events.level_unlocked.emit(&"c1m2")
	var error := save_progress()
	if error != OK:
		push_warning("FrontendManager: completed level could not be saved (%d)" % error)


func _validate_level_set(value: Variant) -> Variant:
	if not value is Dictionary:
		return null
	var result := {}
	for raw_key: Variant in value:
		if not raw_key is String:
			return null
		var id := StringName(raw_key)
		if not GameConfig.LEVEL_REGISTRY.has(id) or not value[raw_key] is bool:
			return null
		if value[raw_key]:
			result[id] = true
	return result


func _normalise_setting(key: StringName, value: Variant) -> Variant:
	if not SETTING_PROPERTIES.has(key):
		return null
	if key in [&"invert_y", &"show_minimap", &"show_damage_numbers"]:
		return value if value is bool else null
	if not (value is float or value is int):
		return null
	var number := float(value)
	if is_nan(number) or is_inf(number):
		return null
	match key:
		&"sensitivity":
			return clampf(number, GameConfig.SETTING_SENSITIVITY_MIN, GameConfig.SETTING_SENSITIVITY_MAX)
		&"ads_sensitivity":
			return clampf(number, GameConfig.SETTING_ADS_SENSITIVITY_MIN, GameConfig.SETTING_ADS_SENSITIVITY_MAX)
		&"fov":
			return clampf(number, GameConfig.SETTING_FOV_MIN, GameConfig.SETTING_FOV_MAX)
		&"sfx_pitch_jitter":
			return clampf(number, GameConfig.SETTING_SFX_PITCH_JITTER_MIN, GameConfig.SETTING_SFX_PITCH_JITTER_MAX)
		_:
			return clampf(number, 0.0, 1.0)


func _default_settings() -> Dictionary:
	return {
		&"sensitivity": GameConfig.SETTING_SENSITIVITY_DEFAULT,
		&"ads_sensitivity": GameConfig.AIM_SENS_FACTOR, &"invert_y": GameConfig.SETTING_INVERT_Y_DEFAULT,
		&"fov": GameConfig.FOV_BASE, &"show_minimap": GameConfig.SETTING_SHOW_MINIMAP_DEFAULT,
		&"show_damage_numbers": GameConfig.SETTING_SHOW_DAMAGE_NUMBERS_DEFAULT,
		&"vol_master": GameConfig.SETTING_VOL_MASTER_DEFAULT, &"vol_sfx": GameConfig.VOL_SFX,
		&"vol_loop": GameConfig.VOL_LOOP, &"vol_ambient": GameConfig.VOL_AMBIENT,
		&"sfx_pitch_jitter": GameConfig.SFX_PITCH_JITTER,
	}


func _write_json(path: String, value: Dictionary) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(value, "\t"))
	return file.get_error()
