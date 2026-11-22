## Rasterise the original launcher SVG with Godot's built-in SVG loader.
## --headless --path godot -s res://tools/bake_launcher_icon.gd -- <frames_directory>
extends SceneTree

const SVG_PATH := "res://assets/branding/snuffers_icon.svg"
const PNG_PATH := "res://assets/branding/snuffers_icon.png"
const SIZES := [16, 24, 32, 48, 64, 128, 256]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() != 1:
		push_error("icon bake requires one absolute frames output directory")
		quit(1)
		return
	var output := arguments[0]
	var error := DirAccess.make_dir_recursive_absolute(output)
	if error != OK:
		push_error("icon frame directory could not be created (%d)" % error)
		quit(1)
		return
	var svg := FileAccess.get_file_as_string(SVG_PATH)
	if svg.is_empty():
		push_error("launcher SVG is missing or empty")
		quit(1)
		return
	var master := Image.new()
	error = master.load_svg_from_string(svg)
	if error != OK or master.get_width() != 1024 or master.get_height() != 1024:
		push_error("launcher SVG did not rasterise to the expected 1024 square (%d)" % error)
		quit(1)
		return
	error = master.save_png(PNG_PATH)
	if error != OK:
		push_error("launcher PNG could not be saved (%d)" % error)
		quit(1)
		return
	for size: int in SIZES:
		var frame := Image.new()
		error = frame.load_svg_from_string(svg, float(size) / 1024.0)
		if error == OK:
			error = frame.save_png(output.path_join("snuffers_%d.png" % size))
		if error != OK or frame.get_width() != size or frame.get_height() != size:
			push_error("launcher icon frame %d could not be produced (%d)" % [size, error])
			quit(1)
			return
		print("ICON_FRAME ", size, "x", size)
	print("ICON_PNG ", ProjectSettings.globalize_path(PNG_PATH))
	quit(0)
