## Settings persistence, deployment guards, menu routing and level-only progress.
extends SceneTree

const TEMP_SETTINGS := "user://frontend_test_settings.json"
const TEMP_PROGRESS := "user://frontend_test_progress.json"

var _assertions := 0
var _failures := 0
var _settings_events: Array = []
var _unlock_events: Array = []
var _deployment_errors: Array = []
var _original_settings: PackedByteArray
var _original_progress: PackedByteArray
var _had_settings := false
var _had_progress := false


func _init() -> void:
	Engine.max_fps = 60
	call_deferred("_run")


func _assert(condition: bool, label: String) -> void:
	_assertions += 1
	if not condition:
		_failures += 1
	print(("PASS: " if condition else "FAIL: ") + label)


func _run() -> void:
	create_timer(80.0).timeout.connect(func() -> void:
		_restore_files()
		push_error("frontend manager verification timed out")
		quit(1))
	var config = root.get_node("GameConfig")
	var state = root.get_node("GameState")
	var events = root.get_node("Events")
	var manager = root.get_node_or_null("FrontendManager")
	_assert(manager != null, "the game has its real FrontendManager service")
	if manager == null:
		print("FRONTEND_MANAGER assertions=", _assertions, " failures=", _failures)
		quit(1)
		return
	_backup_files()
	events.settings_changed.connect(func(key: StringName, value: Variant) -> void: _settings_events.append([key, value]))
	events.level_unlocked.connect(func(id: StringName) -> void: _unlock_events.append(id))
	events.level_deployment_failed.connect(func(id: StringName, error: Error) -> void: _deployment_errors.append([id, error]))
	manager.reset_settings()
	_assert(is_equal_approx(manager.get_setting(&"fov"), config.FOV_BASE), "settings reset preserves the frozen default FOV")
	var selected := {
		&"sensitivity": 3.1, &"ads_sensitivity": 0.65, &"invert_y": true,
		&"fov": 93.0, &"show_minimap": false, &"show_damage_numbers": false,
		&"vol_master": 0.7, &"vol_sfx": 0.3, &"vol_loop": 0.2,
		&"vol_ambient": 0.15, &"sfx_pitch_jitter": 0.0,
	}
	_settings_events.clear()
	for key: StringName in selected:
		_assert(manager.set_setting(key, selected[key]), "settings accepts %s" % key)
		_assert(manager.get_setting(key) == selected[key], "%s selected value is read back" % key)
	_assert(_settings_events.size() == 11, "all eleven selected settings broadcast their real event")
	_assert(config.view_sensitivity == 3.1 and config.setting_fov == 93.0 and config.setting_invert_y, "selected settings write GameConfig's runtime copies")
	_assert(FileAccess.file_exists(config.SETTINGS_PATH), "changing a setting persists the default settings file")
	var events_before := _settings_events.size()
	_assert(not manager.set_setting(&"unknown", 1.0), "unknown setting is rejected")
	_assert(not manager.set_setting(&"invert_y", 1.0), "boolean setting rejects numeric input")
	_assert(not manager.set_setting(&"fov", "90"), "numeric setting rejects a string")
	_assert(not manager.set_setting(&"fov", NAN), "numeric setting rejects NaN")
	_assert(not manager.set_setting(&"vol_sfx", INF), "numeric setting rejects infinity")
	_assert(_settings_events.size() == events_before and manager.get_setting(&"fov") == 93.0, "rejected settings leave state and events unchanged")
	_assert(manager.set_setting(&"fov", 200.0) and manager.get_setting(&"fov") == config.SETTING_FOV_MAX, "FOV clamps to its approved maximum")
	_assert(manager.set_setting(&"sensitivity", -1.0) and manager.get_setting(&"sensitivity") == config.SETTING_SENSITIVITY_MIN, "sensitivity clamps to its approved minimum")
	_assert(manager.set_setting(&"sfx_pitch_jitter", 0.7) and manager.get_setting(&"sfx_pitch_jitter") == config.SETTING_SFX_PITCH_JITTER_MAX, "gun pitch jitter clamps to its approved 0.3 maximum")
	for key: StringName in selected:
		manager.set_setting(key, selected[key])
	_assert(manager.save_settings(TEMP_SETTINGS) == OK, "settings save to an explicit independent path")
	manager.reset_settings()
	_assert(manager.load_settings(TEMP_SETTINGS) == OK, "settings load from an explicit independent path")
	for key: StringName in selected:
		_assert(manager.get_setting(key) == selected[key], "%s survives a disk settings roundtrip" % key)
	_write_text(TEMP_SETTINGS, "{ invalid json")
	_assert(manager.load_settings(TEMP_SETTINGS) != OK and manager.get_setting(&"fov") == 93.0, "corrupt settings are rejected without a partial apply")
	_write_text(TEMP_SETTINGS, JSON.stringify({"fov": 85.0, "invert_y": "false"}))
	_assert(manager.load_settings(TEMP_SETTINGS) != OK and manager.get_setting(&"fov") == 93.0, "wrong typed settings are rejected atomically")
	if "--settings-only" in OS.get_cmdline_user_args():
		_restore_files()
		print("FRONTEND_MANAGER assertions=", _assertions, " failures=", _failures)
		quit(1 if _failures > 0 else 0)
		return
	state.levels_unlocked = {&"c1m1": true, &"range": true}
	state.levels_completed = {}
	_assert(manager.is_level_unlocked(&"c1m1") and manager.is_level_unlocked(&"range"), "the campaign entrance and range are initially unlocked")
	_assert(not manager.is_level_unlocked(&"c1m2") and not manager.is_level_unlocked(&"invalid"), "the warehouse and unknown ids are initially locked")
	state.hp = 39.0
	state.kills = 12
	state.gate_key_have = true
	_assert(manager.start_operation(&"invalid") != OK, "deployment rejects an unknown level")
	_assert(manager.start_operation(&"c1m2") != OK, "deployment rejects a locked level")
	_assert(state.hp == 39.0 and state.kills == 12 and state.gate_key_have, "rejected deployment preserves current task state")
	events.level_selected.emit(&"invalid")
	events.level_selected.emit(&"c1m2")
	_assert(_deployment_errors.size() == 2 and _deployment_errors[0][0] == &"invalid" and _deployment_errors[1][0] == &"c1m2", "rejected deployment requests broadcast their precise failures")
	_assert(state.hp == 39.0 and state.kills == 12, "rejected bus deployment requests preserve the live operation")
	_assert(not manager.can_continue() and manager.get_records().is_empty(), "there is no fabricated continue action or task save record")
	state.levels_unlocked[&"c1m2"] = true
	state.levels_completed[&"c1m1"] = true
	_assert(manager.save_progress(TEMP_PROGRESS) == OK, "level-only progress saves to disk")
	state.levels_unlocked = {}
	state.levels_completed = {}
	_assert(manager.load_progress(TEMP_PROGRESS) == OK, "level-only progress loads from disk")
	_assert(manager.is_level_unlocked(&"c1m2") and state.levels_completed.get(&"c1m1", false), "warehouse unlock and campaign completion survive the progress roundtrip")
	_assert(manager.is_level_unlocked(&"c1m1") and manager.is_level_unlocked(&"range"), "loading progress preserves the initial unlocks")
	_write_text(TEMP_PROGRESS, "[]")
	_assert(manager.load_progress(TEMP_PROGRESS) != OK and manager.is_level_unlocked(&"c1m2"), "invalid progress does not erase an existing unlock")
	var link = load("res://scripts/levels/scene_link.gd")
	link.arrive_anchor = "stale_anchor"
	link._immune_until = 9999999
	link.enemy_snapshots = {"old": [{"name": "dead"}]}
	link.pickup_snapshots = {"old": []}
	state.mission_points = {"old": {}}
	_assert(manager.start_operation(&"range") == OK, "real range deployment begins successfully")
	await process_frame
	await process_frame
	_assert(current_scene != null and current_scene.scene_file_path == config.LEVEL_REGISTRY[&"range"].scene_path, "deployment enters the registered native range scene")
	_assert(state.current_level == &"range" and not state.gate_key_have and state.hp == config.HEALTH_MAX, "a deployed operation resets gameplay state and sets its level")
	_assert(link.arrive_anchor.is_empty() and link._immune_until == 0 and link.enemy_snapshots.is_empty() and link.pickup_snapshots.is_empty(), "fresh deployment clears all previous SceneLink transfer state")
	_assert(manager.is_level_unlocked(&"c1m2"), "normal deployment preserves campaign unlocks")
	events.mission_completed.emit()
	_assert(not state.levels_completed.has(&"range"), "completing the range never counts as campaign progress")
	_assert(manager.show_menu(&"settings") == OK, "return routing opens the real menu")
	await process_frame
	await process_frame
	_assert(current_scene != null and current_scene.scene_file_path == config.MENU_SCENE_PATH, "real menu scene is current after return routing")
	_assert(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and not paused, "menu routing releases the mouse and clears pause")
	# The scene-change handler is driven through the real SceneTree signal.
	# A path-only node avoids instantiating two full worlds to verify this one transition.
	var menu := current_scene
	current_scene = null
	menu.queue_free()
	await process_frame
	var marker := Node.new()
	root.add_child(marker)
	current_scene = marker
	marker.scene_file_path = config.LEVEL_REGISTRY[&"c1m1"].scene_path
	state.levels_unlocked = {&"c1m1": true, &"range": true}
	state.levels_completed = {}
	state.current_level = &"c1m1"
	scene_changed.emit()
	marker.scene_file_path = config.LEVEL_REGISTRY[&"c1m2"].scene_path
	scene_changed.emit()
	_assert(state.current_level == &"c1m2" and manager.is_level_unlocked(&"c1m2") and state.levels_completed.get(&"c1m1", false), "the established native street-to-warehouse transition unlocks and completes c1m1")
	_assert(_unlock_events.has(&"c1m2") and FileAccess.file_exists(config.PROGRESS_PATH), "native warehouse transition broadcasts and persists its unlock")
	state.current_level = &"c1m2"
	events.mission_completed.emit()
	_assert(state.levels_completed.get(&"c1m2", false), "official mission completion records the current warehouse")
	current_scene = null
	marker.queue_free()
	await process_frame
	_assert(manager.start_new_operation() == OK, "new operation begins the real first campaign scene")
	await process_frame
	await process_frame
	_assert(current_scene != null and current_scene.scene_file_path == config.LEVEL_REGISTRY[&"c1m1"]["scene_path"], "new operation uses the registered first campaign scene")
	_assert(state.current_level == &"c1m1" and not manager.is_level_unlocked(&"c1m2") and state.levels_completed.is_empty(), "new operation clears completed progress and reapplies the initial unlocks")
	if current_scene != null:
		current_scene.queue_free()
		current_scene = null
	await process_frame
	await process_frame
	_restore_files()
	print("FRONTEND_MANAGER assertions=", _assertions, " failures=", _failures)
	quit(1 if _failures > 0 else 0)


func _backup_files() -> void:
	var config = root.get_node("GameConfig")
	_had_settings = FileAccess.file_exists(config.SETTINGS_PATH)
	_had_progress = FileAccess.file_exists(config.PROGRESS_PATH)
	if _had_settings:
		_original_settings = FileAccess.get_file_as_bytes(config.SETTINGS_PATH)
	if _had_progress:
		_original_progress = FileAccess.get_file_as_bytes(config.PROGRESS_PATH)


func _restore_files() -> void:
	var config = root.get_node("GameConfig")
	_restore_file(config.SETTINGS_PATH, _had_settings, _original_settings)
	_restore_file(config.PROGRESS_PATH, _had_progress, _original_progress)
	for path: String in [TEMP_SETTINGS, TEMP_PROGRESS]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _restore_file(path: String, existed: bool, bytes: PackedByteArray) -> void:
	if existed:
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file != null:
			file.store_buffer(bytes)
	elif FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _write_text(path: String, content: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(content)
