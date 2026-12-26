extends CanvasLayer

# Shows a row of choice cards on level up. Generic: each choice is a Dictionary
# { id, topic, title, description, note, lesson }. Emits the chosen id.
signal choice_selected(choice_id: StringName)

const BlockLessons := preload("res://Scripts/block_lessons.gd")
const CARD_SIZE := Vector2(270, 340)

@onready var choices_container: HBoxContainer = $Panel/Content/Choices

# Make the screen process even while the game is paused
func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("pausing_overlay")

func show_choices(choices: Array, title := "Level Up!") -> void:
	$Panel/Content/Title.text = title
	# Clear any leftover buttons from a previous level up
	for child in choices_container.get_children():
		child.queue_free()

	# Pause the game while choosing
	get_tree().paused = true
	visible = true

	for choice in choices:
		choices_container.add_child(_build_choice_button(choice))

# A card: topic, name, what the block does, then the real idea behind it.
func _build_choice_button(choice: Dictionary) -> Button:
	var topic: Dictionary = BlockLessons.TOPICS[choice["topic"]]
	var btn := Button.new()
	btn.custom_minimum_size = CARD_SIZE
	btn.pressed.connect(_on_choice_pressed.bind(choice["id"]))

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE  # clicks go to the button
	btn.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(column)
	column.add_child(_card_label(topic["label"], 14, topic["color"]))
	column.add_child(_card_label(choice["title"], 22, Color.WHITE))
	column.add_child(_card_label(choice["description"], 16, Color(0.85, 0.85, 0.85)))
	if choice["note"] != "":
		column.add_child(_card_label(choice["note"], 14, Color(0.6, 0.6, 0.6)))
	var lesson := _card_label(choice["lesson"], 15, topic["color"])
	lesson.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lesson.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	column.add_child(lesson)
	return btn

func _card_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _on_choice_pressed(choice_id: StringName) -> void:
	# Close ourselves *before* emitting: a listener may re-pause (e.g. open the
	# block editor), and we must not stomp that after the fact.
	visible = false
	get_tree().paused = false
	choice_selected.emit(choice_id)
