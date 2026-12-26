extends Node

# Autoload. The player's options: applies them, and keeps them in a file of their own.
# Read one with e.g. `Settings.reduce_flashing`, change one with `Settings.change()`.

signal changed

# The values each option may have. Defaults are the starting values of the variables below.
const CHOICES := {
	"fullscreen": [false, true],
	"vsync": [true, false],
	"max_fps": [30, 60, 120, 144, 240, 0],  # 0 is unlimited
	"pause_in_background": [false, true],
	"color_filter": ["off", "protanopia", "deuteranopia", "tritanopia"],
	"text_size": [100, 115, 130],  # percent
	"reduce_flashing": [false, true],
	"reduce_motion": [false, true],
}
# Options that are a whole percentage, with the lowest one allowed.
const PERCENTAGES := { "master_volume": 0, "music_volume": 0, "effects_volume": 0, "color_filter_strength": 50 }
const BUSES := { "master_volume": &"Master", "music_volume": &"Music", "effects_volume": &"SFX" }
const COLOR_FILTER := preload("res://Scripts/color_filter.gdshader")

# Every action has a main and a second key; KEY_NONE is an empty slot.
const ACTIONS: Array[StringName] = [&"move_up", &"move_down", &"move_left", &"move_right", &"toggle_block_editor", &"pause"]

var master_volume := 100
var music_volume := 100
var effects_volume := 100
var fullscreen := false
var vsync := true
var max_fps := 0
var pause_in_background := false
var color_filter := "off"
var color_filter_strength := 100
var text_size := 100
var reduce_flashing := false
var reduce_motion := false  # only what moves for show, never what the player has to react to
var keys := {}  # action -> [main, second] physical keys

var _path := "user://settings.cfg"
var _defaults := {}
var _default_keys := {}
var _filter_layer: CanvasLayer
var _filter_material: ShaderMaterial
var _normal_font_size := 0
var _normal_type_sizes := {}  # [type, name] -> size, for types the theme sizes separately

func _ready() -> void:
	for option in CHOICES.keys() + PERCENTAGES.keys():
		_defaults[option] = get(option)
	for action in ACTIONS:
		_default_keys[action] = _keys_in_input_map(action)
	_build_color_filter()
	for type in _theme().get_font_size_type_list():
		for size_name in _theme().get_font_size_list(type):
			_normal_type_sizes[[type, size_name]] = _theme().get_font_size(size_name, type)
	_normal_font_size = _theme().default_font_size
	get_tree().node_added.connect(_scale_text)
	use_file(_path)

# Tests use a file of their own, so they never touch the player's.
func use_file(path: String) -> void:
	_path = path
	var file := ConfigFile.new()
	file.load(path)  # missing or unreadable: everything keeps its default
	for option in _defaults:
		var saved: Variant = file.get_value("options", option, _defaults[option])
		set(option, saved if _is_valid(option, saved) else _defaults[option])
	var saved_keys := {}
	for action in ACTIONS:
		saved_keys[action] = file.get_value("keys", action, _default_keys[action])
	keys = (saved_keys if _are_valid_keys(saved_keys) else _default_keys).duplicate(true)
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
	keys = _default_keys.duplicate(true)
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
	for action in ACTIONS:
		file.set_value("keys", action, keys[action])
	if file.save(_path) != OK:
		push_error("Couldn't save the options to %s" % _path)

func _apply() -> void:
	_apply_volumes()
	_apply_display()
	_apply_color_filter()
	_apply_text_size()
	_apply_keys()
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

# For sizes that have to grow with the text in them, such as cards.
func text_scale() -> float:
	return text_size / 100.0

func _apply_text_size() -> void:
	var default_size := roundi(_normal_font_size * text_scale())
	if _theme().default_font_size != default_size:
		_theme().default_font_size = default_size
		for key in _normal_type_sizes:
			_theme().set_font_size(key[1], key[0], roundi(_normal_type_sizes[key] * text_scale()))
	for control in get_tree().root.find_children("*", "Control", true, false):
		_scale_text(control)

# The project's own theme if it has one, or else Godot's.
func _theme() -> Theme:
	return ThemeDB.get_project_theme() if ThemeDB.get_project_theme() != null else ThemeDB.get_default_theme()

# Controls with a font size of their own ignore the theme's, so scale those one by one,
# from the size they were made with.
func _scale_text(node: Node) -> void:
	var control := node as Control
	if control == null or not control.has_theme_font_size_override("font_size"):
		return
	if not control.has_meta("normal_font_size"):
		if text_size == 100:
			return
		control.set_meta("normal_font_size", control.get_theme_font_size("font_size"))
	control.add_theme_font_size_override("font_size", roundi(control.get_meta("normal_font_size") * text_scale()))

# === Keys ===

# Give an action a new key. If the key was in use, the two swap, so nothing ends up without
# one. Returns false, changing nothing, if that can't be done.
func change_key(action: StringName, slot: int, key: Key) -> bool:
	if is_fixed_key(action, slot) or key == KEY_ESCAPE or key == KEY_NONE:
		return false
	var replaced: Key = keys[action][slot]
	var user := find_key(key)
	if not user.is_empty():
		if replaced == KEY_NONE and user[0] != action and keys[user[0]][1 - user[1]] == KEY_NONE:
			return false
		keys[user[0]][user[1]] = replaced
	keys[action][slot] = key
	_apply()
	_save()
	return true

# [action, slot] of what uses this key, or [] if it's free.
func find_key(key: Key) -> Array:
	for action in ACTIONS:
		if key in keys[action]:
			return [action, keys[action].find(key)]
	return []

# What's printed on a key on the player's own keyboard.
func key_name(physical: Key) -> String:
	if physical == KEY_NONE:
		return "-"
	if physical == KEY_ESCAPE:
		return "Esc"
	var label := physical
	if DisplayServer.get_name() != "headless":
		label = DisplayServer.keyboard_get_label_from_physical(physical)
	return OS.get_keycode_string(label if label != KEY_NONE else physical)

func first_key_name(action: StringName) -> String:
	return key_name(keys[action][0] if keys[action][0] != KEY_NONE else keys[action][1])

# Esc always pauses, so there is a way out whatever the other keys are.
func is_fixed_key(action: StringName, slot: int) -> bool:
	return action == &"pause" and slot == 0

func _apply_keys() -> void:
	for action in ACTIONS:
		if _keys_in_input_map(action) == keys[action]:
			continue
		for event in InputMap.action_get_events(action):
			if event is InputEventKey:
				InputMap.action_erase_event(action, event)
		for key in keys[action]:
			if key != KEY_NONE:
				var event := InputEventKey.new()
				event.physical_keycode = key
				InputMap.action_add_event(action, event)

func _keys_in_input_map(action: StringName) -> Array:
	var found: Array = []
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			found.append(int(event.physical_keycode))
	found.resize(2)
	return found.map(func(key: Variant) -> int: return key if key != null else KEY_NONE)

func _are_valid_keys(saved: Dictionary) -> bool:
	var seen: Array = []
	for action in ACTIONS:
		var pair: Variant = saved[action]
		if not pair is Array or pair.size() != 2 or not pair.all(func(key: Variant) -> bool: return key is int):
			return false
		if pair == [KEY_NONE, KEY_NONE]:
			return false
		for key in pair:
			if key in seen or key < 0 or (key > 0 and OS.get_keycode_string(key) == ""):
				return false
			if key != KEY_NONE:
				seen.append(key)
	return saved[&"pause"][0] == KEY_ESCAPE
