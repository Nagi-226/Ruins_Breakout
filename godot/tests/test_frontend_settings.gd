## Native settings consumption regression: camera/input, audio buses and HUD.
## Run with --path godot -s res://tests/test_frontend_settings.gd (native graphics).
## The headless dummy display cannot capture mouse motion; retain production guards.
extends SceneTree

var _assertions := 0
var _failures := 0


func _init() -> void:
	Engine.max_fps = 60
	call_deferred("_run")


func _assert(condition: bool, label: String) -> void:
	_assertions += 1
	if not condition:
		_failures += 1
	print(("PASS: " if condition else "FAIL: ") + label)


func _run() -> void:
	create_timer(50.0).timeout.connect(func() -> void:
		push_error("native frontend settings verification timed out")
		quit(1))
	var config = root.get_node("GameConfig")
	var state = root.get_node("GameState")
	var events = root.get_node("Events")
	config.setting_fov = 94.0
	config.setting_ads_sensitivity = 0.75
	config.setting_invert_y = true
	config.view_sensitivity = 2.0
	state.reset()
	var player = load("res://scenes/player/player.tscn").instantiate()
	root.add_child(player)
	player.set_physics_process(false)
	player.set_process(false)
	await process_frame
	_assert(is_equal_approx(player._camera.fov, 94.0), "native player starts with the selected hip FOV")
	state.is_aiming = true
	player._pitch = 0.0
	player.rotation.y = 0.0
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(10.0, 10.0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player._unhandled_input(motion)
	var expected: float = 10.0 * config.MOUSE_SENS_BASE * config.view_sensitivity * 0.75
	_assert(is_equal_approx(player.rotation.y, -expected), "native ADS input uses the selected sensitivity multiplier (mode=%d, actual=%.6f, expected=%.6f)" % [Input.mouse_mode, player.rotation.y, -expected])
	_assert(is_equal_approx(player._pitch, expected), "native inverted Y input turns positive mouse Y into positive pitch (actual=%.6f, expected=%.6f)" % [player._pitch, expected])
	state.is_aiming = false
	config.setting_fov = 88.0
	events.settings_changed.emit(&"fov", 88.0)
	_assert(is_equal_approx(player._camera.fov, 88.0), "native idle camera updates immediately after a FOV setting event")
	# Preserve each weapon's approved ADS FOV while changing hip FOV.
	state.is_aiming = true
	player._ads_weight = 1.0
	player._camera.fov = config.RIFLE_ADS_FOV
	config.setting_fov = 97.0
	events.settings_changed.emit(&"fov", 97.0)
	_assert(is_equal_approx(player._camera.fov, config.RIFLE_ADS_FOV), "FOV setting does not replace the current weapon's ADS FOV")
	for weapon_id: StringName in [&"sig516", &"sr25", &"m700"]:
		state.current_weapon = weapon_id
		var zooms: Array = [4] if weapon_id == &"sig516" else ([16, 32] if weapon_id == &"sr25" else [16, 32, 64])
		var actual: Array = player._scope_fovs()
		_assert(actual.size() == zooms.size(), "%s keeps its approved magnification count" % weapon_id)
		for index in mini(actual.size(), zooms.size()):
			var expected_fov := rad_to_deg(2.0 * atan(tan(deg_to_rad(97.0) * 0.5) / float(zooms[index])))
			_assert(is_equal_approx(actual[index], expected_fov), "%s retains real %dx magnification with a selected 97-degree base FOV" % [weapon_id, zooms[index]])
	player.queue_free()
	await process_frame
	await process_frame
	state.is_aiming = false
	config.setting_vol_master = 0.7
	config.setting_vol_sfx = 0.35
	config.setting_vol_loop = 0.2
	config.setting_vol_ambient = 0.15
	config.setting_sfx_pitch_jitter = 0.0
	var audio = load("res://scripts/ui/audio_manager.gd").new()
	root.add_child(audio)
	await process_frame
	_assert_bus(&"Master", 0.7)
	_assert_bus(&"sfx", 0.35)
	_assert_bus(&"loop", 0.2)
	_assert_bus(&"ambient", 0.15)
	config.setting_vol_sfx = 0.23
	events.settings_changed.emit(&"vol_sfx", 0.23)
	_assert_bus(&"sfx", 0.23)
	audio.play_sfx(&"rifle")
	var pitch_ok := false
	for child in audio.get_children():
		if child is AudioStreamPlayer and child != audio._ambient_player:
			pitch_ok = is_equal_approx(child.pitch_scale, 1.0)
	_assert(pitch_ok, "zero selected gun pitch jitter gives an unshifted real sound player")
	audio.queue_free()
	await process_frame
	config.setting_show_minimap = false
	config.setting_show_damage_numbers = false
	var hud = load("res://scenes/ui/hud.tscn").instantiate()
	root.add_child(hud)
	await process_frame
	_assert(not hud.get_node("Minimap").visible, "native HUD starts with the minimap disabled")
	events.damage_dealt.emit(105.0, false)
	_assert(not hud._damage_label.visible, "native HUD does not show damage numbers when disabled")
	config.setting_show_minimap = true
	events.settings_changed.emit(&"show_minimap", true)
	_assert(hud.get_node("Minimap").visible, "native HUD enables the minimap immediately")
	config.setting_show_damage_numbers = true
	events.settings_changed.emit(&"show_damage_numbers", true)
	events.damage_dealt.emit(140.0, false)
	_assert(hud._damage_label.visible and hud._damage_label.text == "140", "native HUD enables real damage numbers immediately")
	config.setting_show_damage_numbers = false
	events.settings_changed.emit(&"show_damage_numbers", false)
	_assert(not hud._damage_label.visible, "disabling damage numbers also hides the current popup")
	hud.queue_free()
	await process_frame
	await process_frame
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	print("FRONTEND_SETTINGS assertions=", _assertions, " failures=", _failures)
	quit(1 if _failures > 0 else 0)


func _assert_bus(bus_name: StringName, expected: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	_assert(index >= 0 and is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(index)), expected), "audio bus %s consumes selected volume %.2f" % [bus_name, expected])
