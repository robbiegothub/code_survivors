extends CanvasLayer

signal continue_pressed

# Shown when a run ends, won or lost: how it went, and the ideas behind what was used.

const BlockLessons := preload("res://Scripts/block_lessons.gd")
const Stages := preload("res://Scripts/stages.gd")
const TEXT_WIDTH := 640.0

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

	var background := ColorRect.new()
	background.color = Color.BLACK
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var center := CenterContainer.new()
	center.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	center.add_child(content)

	_add_text("Stage complete!" if won else "Program stopped", 36, Color(0.45, 0.9, 0.6) if won else Color(0.95, 0.45, 0.45))
	_add_text("You beat %s" % stage["boss"]["name"] if won else "Stage: %s" % stage["title"], 20, Color.WHITE)
	_add_text("Time %02d:%02d      Kills %d      Level %d" % [int(seconds) / 60, int(seconds) % 60, kills, level], 18, Color(0.85, 0.85, 0.85))

	if unlocked:
		_add_text("New stage unlocked: %s%s" % [Stages.ALL[next]["title"], "" if Stages.is_built(next) else " (coming soon)"], 20, Color(1.0, 0.85, 0.5))
	var lessons := BlockCatalog.get_run_lessons(3)
	if won or not lessons.is_empty():
		_add_text("Ideas from this run", 20, Color.WHITE)
	if won:
		_add_text("%s: %s" % [stage["boss"]["name"], stage["boss"]["lesson"]], 16, Color(1.0, 0.85, 0.5))
	for lesson in lessons:
		_add_text("%s: %s" % [lesson["title"], lesson["lesson"]], 16, BlockLessons.TOPICS[lesson["topic"]]["color"])

	var first: Button
	if won and Stages.is_built(next):
		first = _add_button("Continue to %s" % Stages.ALL[next]["title"], _on_continue)
		_add_button("Play Again", SceneManager.start_game)
	else:
		first = _add_button("Play Again" if won else "Try Again", SceneManager.start_game)
	first.grab_focus.call_deferred()
	_add_button("Choose Stage", SceneManager.go_to_stages)
	_add_button("Main Menu", SceneManager.go_to_menu)

func _on_continue() -> void:
	visible = false
	continue_pressed.emit()

func _add_text(text: String, font_size: int, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = TEXT_WIDTH
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	content.add_child(label)

func _add_button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.x = 200.0
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(action)
	content.add_child(button)
	return button
