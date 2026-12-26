extends CanvasLayer

signal continue_pressed

# Shown when a run ends, won or lost: how it went, and the ideas behind what was used.

const BlockLessons := preload("res://Scripts/block_lessons.gd")
const Stages := preload("res://Scripts/stages.gd")
const Look := preload("res://Scripts/look.gd")
const Backdrop := preload("res://Scripts/backdrop.gd")
const EndScene := preload("res://Scripts/end_scene.gd")
const IDEA_SIZE := Vector2(452, 92)

var content: VBoxContainer

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	add_to_group("pausing_overlay")

# `next` is the stage after this one, and `unlocked` whether this run just unlocked it.
func show_result(won: bool, stage: Dictionary, seconds: float, kills: int, level: int, next: int, unlocked: bool) -> void:
	for old in get_children():
		old.queue_free()
	get_tree().paused = true
	visible = true

	var backdrop := Backdrop.new()
	backdrop.threats = not won
	backdrop.light_radius = 1.0  # keeps the board quiet behind the words
	backdrop.modulate = Color(0.8, 0.8, 0.8)
	add_child(backdrop)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 18)
	center.add_child(content)

	# What happened: a picture, the result and the numbers.
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 34)
	content.add_child(top)
	var scene := EndScene.new()
	scene.won = won
	scene.boss_art = stage["boss"].has("picture")
	top.add_child(scene)
	var result := VBoxContainer.new()
	result.alignment = BoxContainer.ALIGNMENT_CENTER
	result.add_theme_constant_override("separation", 6)
	top.add_child(result)
	var title := Look.label("Stage complete!" if won else "Program stopped", 40, Look.MINT if won else Color("ff8c9a"))
	title.add_theme_font_override("font", Look.bold())
	result.add_child(title)
	result.add_child(Look.label("You beat %s" % stage["boss"]["name"] if won else "Stage: %s" % stage["title"], 20))
	if unlocked:
		result.add_child(Look.label("New stage unlocked: %s%s" % [Stages.ALL[next]["title"], "" if Stages.is_built(next) else " (coming soon)"], 18, Look.HOT))
	var numbers := HBoxContainer.new()
	numbers.add_theme_constant_override("separation", 10)
	result.add_child(numbers)
	for number: Array in [["Time", "%02d:%02d" % [int(seconds) / 60, int(seconds) % 60]], ["Kills", str(kills)], ["Level", str(level)]]:
		numbers.add_child(_number(number[0], number[1]))

	var lessons := BlockCatalog.get_run_lessons(3)
	if won or not lessons.is_empty():
		var heading := Look.label("Ideas from this run", 20)
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		content.add_child(heading)
		var ideas := HFlowContainer.new()
		ideas.alignment = FlowContainer.ALIGNMENT_CENTER
		ideas.custom_minimum_size.x = _idea_width() * 2.0 + 14.0
		ideas.add_theme_constant_override("h_separation", 14)
		ideas.add_theme_constant_override("v_separation", 14)
		content.add_child(ideas)
		if won:
			ideas.add_child(_idea(stage["boss"]["name"], stage["boss"]["lesson"], stage["boss"].get("picture", "res://Assets/art/stages/%d.svg" % next), Look.HOT))
		for lesson in lessons:
			ideas.add_child(_idea(lesson["title"], lesson["lesson"], lesson["picture"], BlockLessons.TOPICS[lesson["topic"]]["color"]))

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 14)
	content.add_child(buttons)
	var first: Button
	if won and Stages.is_built(next):
		first = _add_button(buttons, "Continue to %s" % Stages.ALL[next]["title"], _on_continue)
		_add_button(buttons, "Play Again", SceneManager.start_game)
	else:
		first = _add_button(buttons, "Play Again" if won else "Try Again", SceneManager.start_game)
	first.theme_type_variation = "MainKey"
	first.custom_minimum_size.x = 260.0
	first.grab_focus.call_deferred()
	_add_button(buttons, "Choose Stage", SceneManager.go_to_stages)
	_add_button(buttons, "Main Menu", SceneManager.go_to_menu)

func _on_continue() -> void:
	visible = false
	continue_pressed.emit()

func _number(what: String, value: String) -> PanelContainer:
	var box := PanelContainer.new()
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 86.0
	column.add_theme_constant_override("separation", -2)
	box.add_child(column)
	for label: Label in [Look.label(value, 24), Look.label(what, 14, Look.DIM)]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)
	return box

# Wider with larger text, so it takes fewer lines and still fits.
func _idea_width() -> float:
	return IDEA_SIZE.x * lerpf(1.0, Settings.text_scale(), 0.6)

# The same picture as on its level-up card, so the idea is easy to place.
func _idea(title: String, lesson: String, picture: String, accent: Color) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(_idea_width(), IDEA_SIZE.y)
	var style := Look.panel(Look.PANEL, Color(accent, 0.55), 2, 12)
	style.set_content_margin_all(10)
	card.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)
	var art := Look.picture(picture, 130)
	art.custom_minimum_size.y = 60.0
	row.add_child(art)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	words.add_child(Look.label(title, 17, accent))
	var text := Look.label(lesson, 14)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(text)
	return card

func _add_button(to: Node, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.x = 190.0
	button.add_theme_font_size_override("font_size", 18)
	button.pressed.connect(action)
	to.add_child(button)
	return button
