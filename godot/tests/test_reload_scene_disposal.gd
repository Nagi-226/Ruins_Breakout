## Real R reloads must leave no suspended timers or ammunition settlement after scene disposal.
extends SceneTree

var _assertions := 0
var _failures := 0
var _reload_events: Array = []

func _init() -> void:
	Engine.max_fps = 60
	call_deferred("_run")

func _assert(condition: bool, label: String) -> void:
	_assertions += 1
	if not condition:
		_failures += 1
	print(("PASS: " if condition else "FAIL: ") + label)

func _run() -> void:
	create_timer(100.0).timeout.connect(func() -> void:
		push_error("reload scene disposal timed out")
		quit(1))
	var state = root.get_node("GameState")
	var events = root.get_node("Events")
	state.reset()
	events.weapon_reloaded.connect(func(id: StringName) -> void: _reload_events.append(id))
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var packed: PackedScene = load("res://scenes/player/player.tscn")
	for fixture: Array in [[&"rifle", "Rifle", &"rifle_reserve"], [&"pistol", "Pistol", &"pistol_reserve"], [&"em86s", "Em86s", &"em86_reserve"], [&"em120r", "Em120r", &"em120r_reserve"]]:
		var id: StringName = fixture[0]
		var mag_key := String(id) + "_mag"
		var stable_count := 0
		for attempt in 3:
			var player = packed.instantiate()
			world.add_child(player)
			player.set_physics_process(false)
			await process_frame
			state.current_weapon = &"rifle"
			state.weapon_unlocked[id] = true
			player._switch_weapon(id)
			state.set(mag_key, 2)
			state.set(fixture[2], 100)
			var weapon = player.get_node("Camera3D/WeaponMount/" + fixture[1])
			var reload_time: float = weapon.weapon_data.reload_time
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			var key := InputEventKey.new()
			key.physical_keycode = KEY_R
			key.keycode = KEY_R
			key.pressed = true
			Input.parse_input_event(key)
			Input.flush_buffered_events()
			await process_frame
			_assert(weapon._is_reloading, "%s disposal round %d starts a real R reload" % [id, attempt])
			key = InputEventKey.new()
			key.physical_keycode = KEY_R
			key.keycode = KEY_R
			key.pressed = false
			Input.parse_input_event(key)
			Input.flush_buffered_events()
			player.queue_free()
			await process_frame
			await create_timer(reload_time + 0.2).timeout
			await process_frame
			_assert(not is_instance_valid(player) and _reload_events.is_empty() and int(state.get(mag_key)) == 2 and int(state.get(fixture[2])) == 100, "%s disposal round %d cannot finish a freed reload or settle old ammunition" % [id, attempt])
			var count := int(Performance.get_monitor(Performance.OBJECT_COUNT))
			print("RELOAD_SCENE_DISPOSAL weapon=", id, " round=", attempt, " remaining_objects=", count)
			if attempt == 0:
				stable_count = count
			else:
				_assert(count <= stable_count, "%s disposal round %d releases its timer and cannot accumulate suspended objects" % [id, attempt])
	world.queue_free()
	current_scene = null
	await process_frame
	await RenderingServer.frame_post_draw
	print("RELOAD_SCENE_DISPOSAL assertions=", _assertions, " failures=", _failures)
	quit(1 if _failures > 0 else 0)
