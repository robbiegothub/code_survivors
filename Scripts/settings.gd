extends Node

# Autoload. The player's options: applies them, and keeps them in a file of their own.
# Read one with e.g. `Settings.vsync`, change one with `Settings.change()`.

signal changed

# The values each option may have. Defaults are the starting values of the variables below.
const CHOICES := {
	"fullscreen": [false, true],
	"vsync": [true, false],
	"max_fps": [30, 60, 120, 144, 240, 0],  # 0 is unlimited
	"color_filter": ["off", "protanopia", "deuteranopia", "tritanopia"],
}
# Options that are a whole percentage, with the lowest one allowed.
const PERCENTAGES := { "master_volume": 0, "music_volume": 0, "effects_volume": 0, "color_filter_strength": 50 }
const BUSES := { "master_volume": &"Master", "music_volume": &"Music", "effects_volume": &"SFX" }
const COLOR_FILTER := preload("res://Scripts/color_filter.gdshader")

var master_volume := 100
var music_volume := 100
var effects_volume := 100
var fullscreen := false
var vsync := true
var max_fps := 0
var color_filter := "off"
var color_filter_strength := 100

var _path := "user://settings.cfg"
var _defaults := {}
var _filter_layer: CanvasLayer
var _filter_material: ShaderMaterial

func _ready() -> void:
	for option in CHOICES.keys() + PERCENTAGES.keys():
		_defaults[option] = get(option)
	_build_color_filter()
	use_file(_path)

# Tests use a file of their own, so they never touch the player's.
func use_file(path: String) -> void:
	_path = path
	var file := ConfigFile.new()
	file.load(path)  # missing or unreadable: everything keeps its default
	for option in _defaults:
		var saved: Variant = file.get_value("options", option, _defaults[option])
		set(option, saved if _is_valid(option, saved) else _defaults[option])
	_apply()

func change(option: String, value: Variant) -> void:
	if not _is_valid(option, value):
		push_error("%s can't be %s" % [option, value])
		return
	if get(option) != value:
		set(option, value)
		_apply()
		_save()

func reset() -> void:
	for option in _defaults:
		set(option, _defaults[option])
	_apply()
	_save()

func _is_valid(option: String, value: Variant) -> bool:
	if option in PERCENTAGES:
		return value is int and value >= PERCENTAGES[option] and value <= 100
	return value in CHOICES[option]

func _save() -> void:
	var file := ConfigFile.new()
	for option in _defaults:
		file.set_value("options", option, get(option))
	if file.save(_path) != OK:
		push_error("Couldn't save the options to %s" % _path)

func _apply() -> void:
	_apply_volumes()
	_apply_display()
	_apply_color_filter()
	changed.emit()

# === Sound ===

func _apply_volumes() -> void:
	for option in BUSES:
		var bus := AudioServer.get_bus_index(BUSES[option])
		if bus < 0:
			continue
		var share: float = get(option) / 100.0
		AudioServer.set_bus_mute(bus, share == 0.0)
		# Squared, because hearing isn't linear: 50% then sounds about half as loud.
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(share * share, 0.0001)))

# === Display ===

func _apply_display() -> void:
	Engine.max_fps = max_fps
	var wanted_vsync := DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED
	if DisplayServer.window_get_vsync_mode() != wanted_vsync:
		DisplayServer.window_set_vsync_mode(wanted_vsync)
	# Only when it differs, so a maximized window stays maximized.
	var window := get_window()
	var is_fullscreen := window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
	if is_fullscreen != fullscreen:
		window.mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED

# === Accessibility ===

func _build_color_filter() -> void:
	_filter_layer = CanvasLayer.new()
	_filter_layer.layer = 1025  # Godot draws popups on 1024
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_filter_material = ShaderMaterial.new()
	_filter_material.shader = COLOR_FILTER
	rect.material = _filter_material
	_filter_layer.add_child(rect)
	add_child(_filter_layer)

func _apply_color_filter() -> void:
	_filter_layer.visible = color_filter != "off"  # hidden, it costs nothing
	_filter_material.set_shader_parameter("mode", CHOICES["color_filter"].find(color_filter))
	_filter_material.set_shader_parameter("strength", color_filter_strength / 100.0)
