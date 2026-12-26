extends Control

# Pick a stage to start from. Beating a stage unlocks the next one.

const Stages := preload("res://Scripts/stages.gd")
const CARD_SIZE := Vector2(250, 170)

var content: VBoxContainer
var cards: Array[Button] = []

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR
	var background := ColorRect.new()
	background.color = Color.BLACK
	background.set_anchors_preset(PRESET_FULL_RECT)
	add_child(background)
	var center := CenterContainer.new()
	center.set_anchors_preset(PRESET_FULL_RECT)
	add_child(center)
	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 20)
	center.add_child(content)
	content.add_child(_label("Choose a stage", 32, Color.WHITE))

	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	content.add_child(grid)
	for i in Stages.ALL.size():
		cards.append(_card(i))
		grid.add_child(cards[i])

	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size.x = 200.0
	back.size_flags_horizontal = SIZE_SHRINK_CENTER
	back.pressed.connect(SceneManager.go_to_menu)
	content.add_child(back)
	# The furthest stage that can be played.
	for card in cards:
		if not card.disabled:
			card.grab_focus()

func _card(index: int) -> Button:
	var stage: Dictionary = Stages.ALL[index]
	var unlocked := Progress.is_unlocked(index)
	var card := Button.new()
	# Only taller with larger text: there is no room for wider cards.
	card.custom_minimum_size = CARD_SIZE * Vector2(1.0, Settings.text_scale())
	card.disabled = not unlocked or not Stages.is_built(index)
	card.pressed.connect(SceneManager.start_game.bind(index))

	var margin := MarginContainer.new()
	margin.set_anchors_preset(PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	margin.mouse_filter = MOUSE_FILTER_IGNORE  # clicks go to the button
	card.add_child(margin)
	var column := VBoxContainer.new()
	column.mouse_filter = MOUSE_FILTER_IGNORE
	margin.add_child(column)

	var status := "Ready to play"
	if not unlocked:
		status = "Locked: beat %s first" % Stages.ALL[index - 1]["title"]
	elif not Stages.is_built(index):
		status = "Unlocked! Coming soon"
	var strong := Color.WHITE if unlocked else Color(0.55, 0.55, 0.55)
	column.add_child(_label("%d. %s" % [index + 1, stage["title"]], 19, strong))
	column.add_child(_label(stage["about"], 15, Color(strong, 0.8)))
	var bottom := _label(status, 14, Color(0.45, 0.9, 0.6) if unlocked else Color(0.6, 0.6, 0.6))
	bottom.size_flags_vertical = SIZE_EXPAND_FILL
	bottom.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	column.add_child(bottom)
	return card

func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label
