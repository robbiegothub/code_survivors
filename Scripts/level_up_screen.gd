extends CanvasLayer

# Shows a row of choice cards on level up. Generic: each choice is a Dictionary
# { id, topic, title, description, note, lesson, picture }. Emits the chosen id.
signal choice_selected(choice_id: StringName)

const BlockLessons := preload("res://Scripts/block_lessons.gd")
const Look := preload("res://Scripts/look.gd")
const CARD_SIZE := Vector2(280, 460)

@onready var choices_container: HBoxContainer = $Panel/Content/Choices

# Make the screen process even while the game is paused
func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("pausing_overlay")

# A second line in the title is shown smaller, so that it still fits with larger text.
func show_choices(choices: Array, title := "Level Up!") -> void:
	var hint := title.get_slice("\n", 1) if title.contains("\n") else ""
	$Panel/Content/Title.text = title.get_slice("\n", 0)
	$Panel/Content/Hint.text = hint
	$Panel/Content/Hint.visible = hint != ""
	$Panel/Content.add_theme_constant_override("separation", 24 if hint == "" else 8)
	# Clear any leftover buttons from a previous level up
	for child in choices_container.get_children():
		child.queue_free()

	# Pause the game while choosing
	get_tree().paused = true
	visible = true

	for choice in choices:
		choices_container.add_child(_build_choice_button(choice))

# A card: a picture of the idea, topic, name, what the block does, then the real idea behind it.
func _build_choice_button(choice: Dictionary) -> Button:
	var topic: Dictionary = BlockLessons.TOPICS[choice["topic"]]
	var accent: Color = topic["color"]
	var btn := Button.new()
	# Wider rather than taller with larger text: there is more room to the sides.
	btn.custom_minimum_size = CARD_SIZE * Vector2(Settings.text_scale(), lerpf(1.0, Settings.text_scale(), 0.6))
	btn.pressed.connect(_on_choice_pressed.bind(choice["id"]))
	btn.add_theme_stylebox_override("normal", Look.panel(Look.PANEL, Look.EDGE, 2, 16))
	btn.add_theme_stylebox_override("hover", Look.panel(Look.PANEL.lightened(0.05), accent, 3, 16))
	btn.add_theme_stylebox_override("pressed", Look.panel(Look.PANEL.lightened(0.1), accent, 3, 16))
	var focus := Look.panel(Color.TRANSPARENT, Look.BONE, 2, 20)
	focus.set_expand_margin_all(5)
	btn.add_theme_stylebox_override("focus", focus)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE  # clicks go to the button
	btn.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(column)
	column.add_child(_picture(choice["picture"], accent))
	column.add_child(_card_label(topic["label"], 14, accent))
	column.add_child(_card_label(choice["title"], 24, Look.BONE))
	column.add_child(_card_label(choice["description"], 16, Color("d5dcd8")))
	if choice["note"] != "":
		column.add_child(_card_label(choice["note"], 14, Look.DIM))
	var line := HSeparator.new()
	var style := StyleBoxLine.new()
	style.color = Color(accent, 0.45)
	style.thickness = 2
	line.add_theme_stylebox_override("separator", style)
	line.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(line)
	column.add_child(_card_label(choice["lesson"], 15, accent))
	return btn

func _picture(path: String, accent: Color) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", Look.panel(Color("0b1418"), Color(accent, 0.55), 2, 10))
	frame.custom_minimum_size.y = 108.0
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var picture := TextureRect.new()
	picture.texture = load(path)
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size.y = 84.0
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(picture)
	return frame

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
