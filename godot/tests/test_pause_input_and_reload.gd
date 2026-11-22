## Native input caches and production reload timers across a paused SceneTree.
## Uses the real cancel bus contract; no gameplay script hooks or fake weapons.
extends SceneTree

var _assertions := 0
var _failures := 0
var _player
var _state
var _events


func _init() -> void:
	Engine.max_fps = 60
	call_deferred("_run")


func _assert(condition: bool, label: String) -> void:
	_assertions += 1
	if not condition:
		_failures += 1
	print(("PASS: " if condition else "FAIL: ") + label)


func _run() -> void:
	create_timer(160.0, true).timeout.connect(func() -> void:
		push_error("native pause input/reload verification timed out")
		quit(1))
	_state = root.get_node("GameState")
	_events = root.get_node("Events")
	var config = root.get_node("GameConfig")
	_state.reset()
	var world := Node3D.new()
	world.name = "PauseFixture"
	root.add_child(world)
	current_scene = world
	world.scene_file_path = config.LEVEL_REGISTRY[&"range"]["scene_path"]
	_state.current_level = &"range"
	_player = load("res://scenes/player/player.tscn").instantiate()
	world.add_child(_player)
	_player.set_physics_process(false)
	await process_frame
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_state.fire_modes[&"rifle"] = &"burst"
	var rifle = _player.get_node("Camera3D/WeaponMount/Rifle")
	_mouse(true)
	await process_frame
	_assert(rifle._trigger_held and rifle._burst_left > 0, "real burst input creates its held-trigger and pending burst caches")
	_events.gameplay_input_cancelled.emit()
	paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_mouse(false)
	await process_frame
	_assert(not rifle._trigger_held and rifle._burst_left == 0, "the pause cancel contract clears held fire and pending burst before lost release events")
	var before_rifle := _rounds(rifle)
	paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await create_timer(0.25, false).timeout
	_assert(_rounds(rifle) == before_rifle, "resuming after releasing the trigger in pause produces no ghost burst")
	_state.weapon_unlocked[&"em127g"] = true
	_player._switch_weapon(&"em127g")
	var gauss = _player.get_node("Camera3D/WeaponMount/Em127g")
	_mouse(true)
	await create_timer(config.EM127G_CHARGE_TIME * 0.2, false).timeout
	_assert(gauss._trigger_held and gauss._charge_elapsed > 0.0, "real EM-127G input accumulates an unfinished charge")
	_events.gameplay_input_cancelled.emit()
	paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_mouse(false)
	await process_frame
	_assert(not gauss._trigger_held and gauss._charge_elapsed == 0.0 and not gauss._charge_fired and not gauss._charged_shot, "pause cancels the actual EM-127G charge caches")
	var before_gauss := _rounds(gauss)
	paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await create_timer(config.EM127G_CHARGE_TIME + 0.1, false).timeout
	_assert(_rounds(gauss) == before_gauss, "resuming after a lost gauss release cannot complete or fire the old charge")
	# Keep physics disabled to inspect the actual key-produced queue before its next tick.
	_key(KEY_SPACE, true)
	await process_frame
	_assert(_player._jump_charge_time > 0.0, "real Space input creates an unfinished jump charge")
	_events.gameplay_input_cancelled.emit()
	_assert(_player._jump_charge_time == 0.0 and not _player._jump_queued and not _player._jump_power_queued, "pause cancels Space charge without queuing a release jump")
	_key(KEY_SPACE, true)
	await process_frame
	_key(KEY_SPACE, false)
	await process_frame
	_assert(_player._jump_queued, "real Space release forms a pending ordinary jump queue")
	_events.gameplay_input_cancelled.emit()
	_assert(not _player._jump_queued and not _player._jump_power_queued, "pause cancels the real pending ordinary jump")
	_player._physics_process(0.0)
	_key(KEY_SPACE, true)
	await process_frame
	_player._physics_process(config.NANO_POWER_JUMP_HOLD_TIME + 0.01)
	_assert(_player._jump_power_queued, "real held Space plus the production physics function forms a power-jump cache")
	_events.gameplay_input_cancelled.emit()
	_assert(_player._jump_charge_time == 0.0 and not _player._jump_queued and not _player._jump_power_queued, "pause clears every power-jump cache without synthesizing Space release")
	_key(KEY_SPACE, false)
	await process_frame
	for fixture: Array in [
		[&"rifle", "Rifle", &"rifle_reserve"],
		[&"pistol", "Pistol", &"pistol_reserve"],
		[&"em86s", "Em86s", &"em86_reserve"],
		[&"em120r", "Em120r", &"em120r_reserve"],
	]:
		var id: StringName = fixture[0]
		_state.weapon_unlocked[id] = true
		_state.fire_modes[id] = &"semi"
		_player._switch_weapon(id)
		var weapon = _player.get_node("Camera3D/WeaponMount/" + fixture[1])
		_state.set(String(id) + "_mag", 2)
		_state.set(fixture[2], 100)
		_key(KEY_R, true)
		await process_frame
		_key(KEY_R, false)
		await process_frame
		_assert(weapon._is_reloading, "%s real R input starts its production reload timer" % id)
		var before_mag: int = int(_state.get(String(id) + "_mag"))
		var before_reserve: int = int(_state.get(fixture[2]))
		_events.gameplay_input_cancelled.emit()
		paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		await create_timer(weapon.weapon_data.reload_time + 0.15, true).timeout
		_assert(weapon._is_reloading and int(_state.get(String(id) + "_mag")) == before_mag and int(_state.get(fixture[2])) == before_reserve, "%s reload time and ammunition settlement remain frozen throughout pause" % id)
		paused = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		await create_timer(weapon.weapon_data.reload_time + 0.15, false).timeout
		_assert(not weapon._is_reloading and int(_state.get(String(id) + "_mag")) > before_mag, "%s reload resumes and settles after its remaining gameplay time" % id)
	paused = false
	_mouse(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	world.queue_free()
	current_scene = null
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	print("PAUSE_INPUT_RELOAD assertions=", _assertions, " failures=", _failures)
	quit(1 if _failures > 0 else 0)


func _rounds(weapon) -> int:
	var id: StringName = weapon.weapon_data.weapon_id
	return int(_state.get(String(id) + "_mag")) + (1 if _state.weapon_chambered.get(id, false) else 0)


func _mouse(pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	Input.parse_input_event(event)


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
