## Real Start-button loading feedback and real Escape-key pause regression.
## Requires the native display driver for captured input and viewport evidence.
extends SceneTree

var _assertions := 0
var _failures := 0
var _original_files := {}
var _manager
var _config
var _events
var _progress_samples: Array = []
var _draw_samples: Array = []
var _finished: Array = []
var _loading_errors: Array = []
var _pause_changes: Array = []
var _resource_progress_valid := true
var _phase: StringName = &""
var _captured := {}
const INVALID_SCENE_PATH := "user://frontend_invalid_operation.tres"


func _init() -> void:
	Engine.max_fps = 60
	call_deferred("_run")


func _assert(condition: bool, label: String) -> void:
	_assertions += 1
	if not condition:
		_failures += 1
	print(("PASS: " if condition else "FAIL: ") + label)


func _run() -> void:
	create_timer(150.0, true).timeout.connect(func() -> void:
		_restore_files()
		push_error("native loading/pause verification timed out")
		quit(1))
	_config = root.get_node("GameConfig")
	_manager = root.get_node("FrontendManager")
	_events = root.get_node("Events")
	var state = root.get_node("GameState")
	for path: String in [_config.SETTINGS_PATH, _config.PROGRESS_PATH]:
		_original_files[path] = FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else null
	_events.operation_loading_progress.connect(_on_progress)
	_events.operation_loading_finished.connect(func(id: StringName) -> void: _finished.append(id))
	_events.operation_loading_failed.connect(func(id: StringName, error: Error) -> void: _loading_errors.append([id, error]))
	_events.game_pause_changed.connect(func(value: bool) -> void: _pause_changes.append(value))
	RenderingServer.frame_post_draw.connect(_on_draw)
	state.levels_unlocked = {&"c1m1": true, &"range": true}
	state.levels_completed = {}
	state.hp = 37.0
	state.kills = 8
	_assert(_manager.request_operation(&"invalid") == ERR_INVALID_PARAMETER and _manager.request_operation(&"c1m2") == ERR_UNAUTHORIZED, "async requests reject unknown and locked levels before altering the current operation")
	_assert(not _manager.is_loading() and state.hp == 37.0 and state.kills == 8, "rejected async requests preserve gameplay state and leave the loading layer closed")
	var menu = load(_config.MENU_SCENE_PATH).instantiate()
	root.add_child(menu)
	current_scene = menu
	await process_frame
	var start_button = menu.get_node("Interface/MainMenu/MenuRow0")
	start_button.pressed.emit()
	_assert(_visible_overlay("LoadingScreen") != null, "the actual Start button immediately displays its native loading overlay")
	_assert(_manager.is_loading() and paused and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "accepted deployment blocks gameplay and releases the mouse immediately")
	_assert(_manager.request_operation(&"range") == ERR_BUSY and _manager.start_operation(&"range") == ERR_BUSY and _manager.show_menu() == ERR_BUSY and not _manager.pause_operation(), "repeated deployment, synchronous deployment, menu routing and user pause reject an active load")
	_assert(state.hp == 37.0 and state.kills == 8 and current_scene == menu, "loading admission and rejected concurrent actions preserve the existing operation before resource validation")
	_key(KEY_ESCAPE)
	_key(KEY_SPACE)
	await process_frame
	_assert(_pause_changes.is_empty(), "Escape and Space during loading cannot open a pause menu or resume gameplay")
	_assert(not menu._exit_dialog.visible and menu._screen == &"main_menu", "loading Escape cannot open the underlying menu's exit dialog or change its screen")
	while _manager.is_loading():
		await process_frame
	_assert(current_scene != null and current_scene.scene_file_path == _config.LEVEL_REGISTRY[&"c1m1"]["scene_path"], "the actual Start button enters the registered campaign scene")
	_assert(_finished == [&"c1m1"] and not paused and _visible_overlay("LoadingScreen") == null, "only the ready campaign emits finished and removes the loading/input barrier")
	_assert(_resource_progress_valid and not _progress_samples.is_empty(), "resource progress is bounded by the real threaded loader value")
	var monotonic := true
	var previous := 0.0
	var phases: Array = []
	for sample: Array in _progress_samples:
		monotonic = monotonic and sample[0] >= previous and sample[0] <= 1.0
		previous = sample[0]
		if not phases.has(sample[1]):
			phases.append(sample[1])
	_assert(monotonic and phases == [&"resources", &"scene", &"ready"] and previous == 1.0, "real loading progresses monotonically through resources, scene initialization and ready")
	var initial_draw := false
	var ready_draw := false
	for sample: Array in _draw_samples:
		initial_draw = initial_draw or (sample[0] == 0.0 and sample[1] == _config.MENU_SCENE_PATH)
		ready_draw = ready_draw or (sample[0] == 100.0 and sample[1] == _config.LEVEL_REGISTRY[&"c1m1"]["scene_path"] and sample[2])
	_assert(initial_draw, "the loading overlay was actually drawn before replacing the previous scene")
	_assert(ready_draw, "a native 100-percent frame was drawn over the ready scene while gameplay was still frozen")
	var player = current_scene.find_child("Player", true, false)
	_assert(player != null, "pause verification uses the actual campaign player")
	if player == null:
		_restore_files()
		quit(1)
		return
	state.is_aiming = true
	_events.player_aim_changed.emit(true)
	_key(KEY_ESCAPE)
	await process_frame
	_assert(paused, "the real Escape event pauses the active game tree")
	_assert(_visible_overlay("PauseMenu") != null, "the real Escape event displays the centered native pause menu")
	_assert(_manager.is_operation_paused() and not state.is_aiming and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "pause owns its tree freeze, cancels aiming and exposes the cursor")
	var pause_ui = _visible_overlay("PauseMenu")
	var panel = pause_ui.get_node("Root/Panel")
	await RenderingServer.frame_post_draw
	_assert(panel.get_global_rect().get_center().is_equal_approx(root.get_visible_rect().get_center()), "the actual pause panel is centered in the game viewport")
	await _capture("pause")
	var frozen_position: Vector3 = player.global_position
	var frozen_velocity: Vector3 = player.velocity
	var frozen_hp: float = state.hp
	var frozen_mag: int = state.rifle_mag
	await create_timer(0.25, true).timeout
	_assert(player.global_position == frozen_position and player.velocity == frozen_velocity and state.hp == frozen_hp and state.rifle_mag == frozen_mag, "real player physics, health and ammunition remain frozen while paused")
	var resume = panel.get_node("ResumeButton")
	_assert(root.gui_get_focus_owner() == resume, "pause opens with the real Resume button focused")
	_key(KEY_S)
	await process_frame
	var settings_button = panel.get_node("SettingsButton")
	_assert(root.gui_get_focus_owner() == settings_button, "S navigates to the actual settings button while the tree remains paused")
	settings_button.pressed.emit()
	await process_frame
	var settings = pause_ui.get_node("Root/SettingsMenu")
	_assert(settings.visible and not panel.visible and paused, "pause settings reuse the actual settings screen without resuming gameplay")
	var fov = settings._setting_controls[&"fov"]
	fov.value = 91.0
	_assert(_manager.get_setting(&"fov") == 91.0 and _config.setting_fov == 91.0, "the actual paused FOV slider updates the same persisted gameplay setting")
	await _capture("pause_settings")
	_key(KEY_ESCAPE)
	await process_frame
	_assert(not settings.visible and panel.visible and paused and root.gui_get_focus_owner() == settings_button, "Escape returns from pause settings to the panel and restores settings focus")
	var quit_button = panel.get_node("QuitButton")
	quit_button.pressed.emit()
	await process_frame
	var confirm = pause_ui.get_node("ConfirmPopup")
	_assert(confirm.visible and paused, "the actual Quit button opens confirmation before quitting")
	await _capture("quit_confirmation")
	_key(KEY_ESCAPE)
	await process_frame
	_assert(not confirm.visible and paused and root.gui_get_focus_owner() == quit_button, "Escape cancels quit, keeps the operation paused and restores Quit focus")
	_key(KEY_ESCAPE)
	await process_frame
	_assert(not paused and not _manager.is_operation_paused() and _visible_overlay("PauseMenu") == null and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "Escape resumes only the owned pause and restores gameplay mouse capture")
	# A failed threaded resource request must preserve the already active scene/state.
	var invalid_resource := Gradient.new()
	_assert(ResourceSaver.save(invalid_resource, INVALID_SCENE_PATH) == OK, "a real non-scene resource fixture is saved for asynchronous failure verification")
	state.hp = 31.0
	state.kills = 13
	var existing_scene := current_scene
	# The registry is immutable. Exercise the real internal threaded failure path
	# with an independent file rather than mutating shipped scenes or configuration.
	_manager._loading = true
	_manager._loading_progress = 0.0
	_manager._loading_mouse_mode = Input.mouse_mode
	_manager._loading_screen.show()
	paused = true
	_events.operation_loading_started.emit(&"range")
	_manager._load_operation(&"range", INVALID_SCENE_PATH, true)
	while _manager.is_loading():
		await process_frame
	_assert(ResourceLoader.load_threaded_get_status(INVALID_SCENE_PATH) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE, "a failed threaded request releases its load token after the failure is reported")
	_assert(_loading_errors.size() == 1 and _loading_errors[0] == [&"range", ERR_FILE_CORRUPT], "invalid packed-scene content reports its real asynchronous load failure")
	_assert(current_scene == existing_scene and state.hp == 31.0 and state.kills == 13 and not paused and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "failed threaded loading preserves the scene, operation state and prior mouse mode")
	paused = true
	_key(KEY_ESCAPE)
	await process_frame
	_assert(paused and not _manager.is_operation_paused() and _visible_overlay("PauseMenu") == null, "Escape cannot claim or clear a pause owned by another system")
	_manager.resume_operation()
	_assert(paused, "resume cannot release another system's pause")
	paused = false
	state.mission_phase = state.MissionPhase.COMPLETED
	_assert(not _manager.pause_operation(), "completed operations reject a new user pause")
	state.mission_phase = state.MissionPhase.GAME_OVER
	_assert(not _manager.pause_operation(), "game-over operations reject a new user pause")
	state.mission_phase = state.MissionPhase.INFILTRATE
	state.weapon_unlocked[&"em120r"] = true
	player._switch_weapon(&"em120r")
	var launcher = player.get_node("Camera3D/WeaponMount/Em120r")
	state.em120r_mag = 2
	state.em120r_reserve = 100
	_key(KEY_R)
	await process_frame
	_assert(launcher._is_reloading, "the actual R event starts the production EM-120R reload before a menu return")
	var reload_time: float = launcher.weapon_data.reload_time
	_key(KEY_ESCAPE)
	await process_frame
	_assert(_manager.is_operation_paused(), "active gameplay can be paused again with a reload in progress")
	var menu_button = panel.get_node("MainMenuButton")
	menu_button.pressed.emit()
	await process_frame
	_assert(confirm.visible and paused, "returning to the menu also requires confirmation")
	confirm.get_ok_button().pressed.emit()
	await process_frame
	await process_frame
	_assert(current_scene != null and current_scene.scene_file_path == _config.MENU_SCENE_PATH and not paused and not _manager.is_operation_paused() and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "confirming return opens the actual home menu and clears the owned pause")
	await create_timer(reload_time + 0.1, true).timeout
	_assert(not is_instance_valid(player) and not is_instance_valid(launcher) and state.em120r_mag == 2 and state.em120r_reserve == 100, "returning during reload destroys the old player and cannot settle old scene ammunition afterward")
	if current_scene != null:
		current_scene.queue_free()
		current_scene = null
	await process_frame
	await RenderingServer.frame_post_draw
	RenderingServer.frame_post_draw.disconnect(_on_draw)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(INVALID_SCENE_PATH))
	await process_frame
	_restore_files()
	print("FRONTEND_LOADING_PAUSE assertions=", _assertions, " failures=", _failures)
	quit(1 if _failures > 0 else 0)


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	event = InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = false
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _on_progress(id: StringName, progress: float, phase: StringName) -> void:
	_phase = phase
	if id != &"c1m1":
		return
	_progress_samples.append([progress, phase])
	if phase == &"resources":
		var loader_progress: Array = []
		ResourceLoader.load_threaded_get_status(_config.LEVEL_REGISTRY[id]["scene_path"], loader_progress)
		_resource_progress_valid = _resource_progress_valid and not loader_progress.is_empty() and progress <= float(loader_progress[0]) * _config.LOADING_RESOURCE_PROGRESS_MAX + 0.00001


func _on_draw() -> void:
	if _manager == null or not _manager.is_loading():
		return
	var layer = _manager._loading_screen
	if layer == null or not layer.visible:
		return
	var value: float = layer.get_node("Root/ProgressBar").value
	_draw_samples.append([value, current_scene.scene_file_path if current_scene != null else "", paused])
	if "--capture" in OS.get_cmdline_user_args():
		var name := "loading_ready" if value == 100.0 else "loading"
		if not _captured.has(name):
			_captured[name] = true
			_save_capture(name)


func _capture(caption: String) -> void:
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		_save_capture(caption)


func _save_capture(caption: String) -> void:
	var output := ProjectSettings.globalize_path("res://../.kimi-tmp/nov22_loading_pause")
	var error := DirAccess.make_dir_recursive_absolute(output)
	if error == OK:
		error = root.get_texture().get_image().save_png(output.path_join(caption + ".png"))
	_assert(error == OK, "native rendering captured " + caption)


func _visible_overlay(node_name: String) -> Node:
	for node in root.find_children(node_name, "", true, false):
		if node is CanvasLayer and node.visible:
			return node
		if node is Control and node.is_visible_in_tree():
			return node
	return null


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
