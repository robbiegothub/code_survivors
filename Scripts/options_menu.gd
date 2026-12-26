extends Control

# The options, shown over the menu that opened it. Every change applies straight away;
# settings.gd does the applying and saving.

signal closed

const Backdrop := preload("res://Scripts/backdrop.gd")
const BlockLessons := preload("res://Scripts/block_lessons.gd")
const LABEL_WIDTH := 400.0
const INPUT_WIDTH := 240.0
const ACTIONS := {
	&"move_up": "Move up",
	&"move_down": "Move down",
	&"move_left": "Move left",
	&"move_right": "Move right",
	&"toggle_block_editor": "Weapon editor",
	&"pause": "Pause",
}

var content: VBoxContainer
var tabs: TabContainer
var reset_button: Button
var inputs := {}               # option name -> the control that changes it
var key_buttons := {}          # action -> its buttons, main key first
var _rows: Array[Array] = []   # for each tab, the controls in each of its rows
var _back: Button
var _refreshers: Array[Callable] = []
var _key_message: Label
var _waiting_for_key: Array = []  # [action, slot] while listening for a new key

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var backdrop := Backdrop.new()
	backdrop.light_radius = 1.0  # keeps the board quiet behind the words
	backdrop.modulate = Color(0.7, 0.7, 0.7)
	backdrop.threats = false
	add_child(backdrop)
	var center := CenterContainer.new()
	center.set_anchors_preset(PRESET_FULL_RECT)
	add_child(center)
	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 14)
	center.add_child(content)
	content.add_child(_label("Options", 32))

	tabs = TabContainer.new()
	tabs.use_hidden_tabs_for_min_size = true  # keeps its size when the tab changes
	content.add_child(tabs)
	_build_sound(_add_tab("Sound"))
	_build_display(_add_tab("Display"))
	_build_accessibility(_add_tab("Accessibility"))
	_build_controls(_add_tab("Controls"))

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 14)
	content.add_child(buttons)
	_back = _button("Back", close)
	buttons.add_child(_back)
	reset_button = _button("Reset to defaults", _on_reset_pressed)
	reset_button.focus_exited.connect(_disarm_reset)
	buttons.add_child(reset_button)

	tabs.tab_changed.connect(_link_rows)
	_link_rows(0)
	hidden.connect(queue_free)  # e.g. when the end screen replaces the pause menu
	Settings.changed.connect(_refresh)
	_refresh()
	tabs.get_tab_bar().grab_focus()

func close() -> void:
	closed.emit()
	queue_free()

func _input(event: InputEvent) -> void:
	if _waiting_for_key.is_empty() or not is_visible_in_tree():
		return
	if event is InputEventMouseButton and event.pressed:
		_stop_waiting("")  # clicking anything else gives up
	elif event is InputEventKey:
		get_viewport().set_input_as_handled()
		# Alt and the Windows key are for switching windows.
		if event.pressed and not event.echo and not event.physical_keycode in [KEY_NONE, KEY_ALT, KEY_META]:
			_on_key_chosen(event.physical_keycode)

func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()  # or the pause menu would close too
		close()

# === Tabs ===

func _build_sound(tab: VBoxContainer) -> void:
	_add_slider(tab, "master_volume", "Master volume")
	_add_slider(tab, "music_volume", "Music")
	_add_slider(tab, "effects_volume", "Sound effects")

func _build_display(tab: VBoxContainer) -> void:
	_add_switch(tab, "fullscreen", "Fullscreen")
	_add_switch(tab, "vsync", "VSync", "Stops the picture from tearing.")
	_add_list(tab, "max_fps", "Frame rate limit",
		{ 30: "30", 60: "60", 120: "120", 144: "144", 240: "240", 0: "No limit" },
		"A lower limit uses less power.")
	_add_switch(tab, "pause_in_background", "Pause in the background", "Pauses when you switch to another window.")

func _build_accessibility(tab: VBoxContainer) -> void:
	_add_list(tab, "color_filter", "Color blindness", {
		"off": "Off", "protanopia": "Red (protanopia)", "deuteranopia": "Green (deuteranopia)",
		"tritanopia": "Blue (tritanopia)" }, "Shifts colors that are hard to tell apart.")
	_add_slider(tab, "color_filter_strength", "Color shift strength")
	_refreshers.append(func() -> void:
		var strength: HSlider = inputs["color_filter_strength"]
		strength.editable = Settings.color_filter != "off"
		strength.get_parent().modulate.a = 1.0 if strength.editable else 0.5)  # Godot leaves it looking usable
	_add_color_samples(tab)
	_add_list(tab, "text_size", "Text size", { 100: "Normal", 115: "Large", 130: "Larger" })
	_add_switch(tab, "reduce_flashing", "Reduce flashing", "Fainter attacks, and nothing flickers.")
	_add_switch(tab, "reduce_motion", "Reduce motion", "The hero, enemies and menus stop bobbing.")

# Colors that mean something in the game, to judge the color blindness setting by.
func _add_color_samples(tab: VBoxContainer) -> void:
	var samples := HBoxContainer.new()
	samples.add_theme_constant_override("separation", 6)
	tab.add_child(samples)
	for topic in BlockLessons.TOPICS.values():
		samples.add_child(_sample(topic["label"], topic["color"]))
	samples.add_child(_sample("Enemy", BlockCatalog.port_color(BlockCatalog.KIND_ENEMY)))

func _sample(text: String, color: Color) -> Label:
	var sample := _label(text, 14)
	sample.size_flags_horizontal = SIZE_EXPAND_FILL
	sample.add_theme_color_override("font_color", Color.BLACK)
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_content_margin_all(4)
	sample.add_theme_stylebox_override("normal", box)
	return sample

func _build_controls(tab: VBoxContainer) -> void:
	for action in ACTIONS:
		var pair := HBoxContainer.new()
		key_buttons[action] = []
		for slot in 2:
			var button := Button.new()
			button.theme_type_variation = "SmallKey"
			button.size_flags_horizontal = SIZE_EXPAND_FILL
			button.pressed.connect(_on_key_button_pressed.bind(action, slot))
			if Settings.is_fixed_key(action, slot):
				button.disabled = true
				button.focus_mode = FOCUS_NONE
			pair.add_child(button)
			key_buttons[action].append(button)
		_add_row(tab, ACTIONS[action], pair, "", key_buttons[action].filter(func(b: Button) -> bool: return not b.disabled))
	_key_message = _label("", 15)
	tab.add_child(_key_message)
	_stop_waiting("")

# === Rows ===

func _add_tab(title: String) -> VBoxContainer:
	var margin := MarginContainer.new()
	margin.name = title
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	tabs.add_child(margin)
	_rows.append([])
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	return column

# `controls`: what the keyboard should stop at, if that isn't `input` itself.
func _add_row(tab: VBoxContainer, title: String, input: Control, hint := "", controls: Array = [input]) -> void:
	_rows.back().append(controls)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	tab.add_child(row)
	var words := VBoxContainer.new()
	words.custom_minimum_size.x = LABEL_WIDTH
	words.add_theme_constant_override("separation", 0)
	words.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(words)
	var name_label := _label(title, 18)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	words.add_child(name_label)
	if hint != "":
		var hint_label := _label(hint, 14)
		hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		hint_label.modulate.a = 0.75
		words.add_child(hint_label)
	input.custom_minimum_size.x = INPUT_WIDTH
	input.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(input)

func _add_slider(tab: VBoxContainer, option: String, title: String, hint := "") -> void:
	var pair := HBoxContainer.new()
	var slider := HSlider.new()
	slider.min_value = Settings.PERCENTAGES[option]
	slider.step = 5
	slider.size_flags_horizontal = SIZE_EXPAND_FILL
	slider.size_flags_vertical = SIZE_SHRINK_CENTER
	pair.add_child(slider)
	var number := _label("", 16)
	number.custom_minimum_size.x = 60.0
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pair.add_child(number)
	_add_row(tab, title, pair, hint, [slider])
	inputs[option] = slider
	# Godot's own sign that a slider is selected is hard to see, so give it a list's outline.
	slider.draw.connect(func() -> void:
		if slider.has_focus(true):
			slider.draw_style_box(slider.get_theme_stylebox("focus", "OptionButton"), Rect2(Vector2.ZERO, slider.size).grow(5.0)))
	slider.value_changed.connect(func(value: float) -> void: Settings.change(option, int(value)))
	_refreshers.append(func() -> void:
		slider.set_value_no_signal(Settings.get(option))
		number.text = "%d%%" % Settings.get(option))

func _add_switch(tab: VBoxContainer, option: String, title: String, hint := "") -> void:
	var switch := CheckButton.new()
	_add_row(tab, title, switch, hint)
	inputs[option] = switch
	switch.toggled.connect(func(on: bool) -> void: Settings.change(option, on))
	_refreshers.append(func() -> void:
		switch.set_pressed_no_signal(Settings.get(option))
		switch.text = "On" if switch.button_pressed else "Off")

# `names`: each value the option can have -> what the player reads.
func _add_list(tab: VBoxContainer, option: String, title: String, names: Dictionary, hint := "") -> void:
	var list := OptionButton.new()
	for value in names:
		list.add_item(names[value])
	_add_row(tab, title, list, hint)
	inputs[option] = list
	get_viewport().size_changed.connect(list.get_popup().hide)  # it wouldn't move along
	list.item_selected.connect(func(index: int) -> void: Settings.change(option, names.keys()[index]))
	_refreshers.append(func() -> void: list.select(names.keys().find(Settings.get(option))))

# Up and down go through the rows in order. Left to itself, Godot skips some.
func _link_rows(tab: int) -> void:
	var rows: Array = [[tabs.get_tab_bar()]] + _rows[tab] + [[_back, reset_button]]
	for i in rows.size() - 1:
		for column in 2:
			var above: Control = rows[i][mini(column, rows[i].size() - 1)]
			var below: Control = rows[i + 1][mini(column, rows[i + 1].size() - 1)]
			if column < rows[i].size():
				above.focus_neighbor_bottom = above.get_path_to(below)
			if column < rows[i + 1].size():
				below.focus_neighbor_top = below.get_path_to(above)
	for row in rows.slice(1):
		for i in row.size():
			row[i].focus_neighbor_left = row[i].get_path_to(row[maxi(i - 1, 0)])
			row[i].focus_neighbor_right = row[i].get_path_to(row[mini(i + 1, row.size() - 1)])

func _refresh() -> void:
	for refresh in _refreshers:
		refresh.call()
	_show_keys()

# === Changing keys ===

func _show_keys() -> void:
	for action in key_buttons:
		for slot in 2:
			key_buttons[action][slot].text = Settings.key_name(Settings.keys[action][slot])
	if not _waiting_for_key.is_empty():
		key_buttons[_waiting_for_key[0]][_waiting_for_key[1]].text = "Press a key"

func _on_key_button_pressed(action: StringName, slot: int) -> void:
	_waiting_for_key = [action, slot]
	_key_message.text = "Press the new key for \"%s\". Esc cancels." % ACTIONS[action]
	_show_keys()

func _on_key_chosen(key: Key) -> void:
	var action: StringName = _waiting_for_key[0]
	var slot: int = _waiting_for_key[1]
	if key == KEY_ESCAPE:
		_stop_waiting("")
		return
	var before := Settings.find_key(key)
	if not Settings.change_key(action, slot, key):
		_stop_waiting("%s is the only key for \"%s\", so it can't be used here." % [Settings.key_name(key), ACTIONS[before[0]]])
	elif not before.is_empty() and before[0] != action:
		var message := "%s was used for \"%s\" and moved here." % [Settings.key_name(key), ACTIONS[before[0]]]
		var instead: Key = Settings.keys[before[0]][before[1]]
		if instead != KEY_NONE:
			message = "%s was used for \"%s\", which is now %s." % [Settings.key_name(key), ACTIONS[before[0]], Settings.key_name(instead)]
		_stop_waiting(message)
	else:
		_stop_waiting("")

func _stop_waiting(message: String) -> void:
	_waiting_for_key = []
	_key_message.text = message if message != "" else "Choose a key to change it. Every action can have two."
	if key_buttons.size() == ACTIONS.size():
		_show_keys()

# === Reset ===

func _on_reset_pressed() -> void:
	if reset_button.has_meta("armed"):
		_disarm_reset()
		Settings.reset()
	else:
		reset_button.set_meta("armed", true)
		reset_button.text = "Press again to reset"

func _disarm_reset() -> void:
	reset_button.remove_meta("armed")
	reset_button.text = "Reset to defaults"

func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.x = 220.0
	button.pressed.connect(action)
	return button

func _label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	return label
