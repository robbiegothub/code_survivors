extends Control

# Pick a stage to start from. Beating a stage unlocks the next one. The stages are chips
# joined by one trace, and the copper is lit as far as the player has got.

const Stages := preload("res://Scripts/stages.gd")
const Look := preload("res://Scripts/look.gd")
const Backdrop := preload("res://Scripts/backdrop.gd")
const HeroLook := preload("res://Scripts/hero_look.gd")
const CARD_SIZE := Vector2(252, 206)
const MAX_CARD_HEIGHT := 243.0  # two rows of these still fit on the screen
const COLUMNS := 4
const LANES := [-6.0, 0.0, 6.0]
const COPPER := Color("d08a4c")

var content: VBoxContainer
var cards: Array[Button] = []
var _grid: GridContainer
var _hero := HeroLook.new()

func _ready() -> void:
	var backdrop := Backdrop.new()
	backdrop.light_radius = 1.0  # the only lit copper is the trace between stages
	backdrop.modulate = Color(0.7, 0.7, 0.7)
	backdrop.threats = false
	add_child(backdrop)
	var center := CenterContainer.new()
	center.set_anchors_preset(PRESET_FULL_RECT)
	add_child(center)
	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 52)  # room for the hero on the top row
	center.add_child(content)

	var top := HBoxContainer.new()
	content.add_child(top)
	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size.x = 110.0
	back.pressed.connect(SceneManager.go_to_menu)
	top.add_child(back)
	var title := Look.label("Choose a stage", 32)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(title)
	var balance := Control.new()  # keeps the title in the middle
	balance.custom_minimum_size.x = 110.0
	top.add_child(balance)

	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", 26)
	_grid.add_theme_constant_override("v_separation", 44)
	_grid.draw.connect(_draw_trace)
	content.add_child(_grid)
	for i in Stages.ALL.size():
		cards.append(_card(i))
		_grid.add_child(cards[i])
	_grid.sort_children.connect(_grid.queue_redraw)

	# The furthest stage that can be played.
	for card in cards:
		if not card.disabled:
			card.grab_focus()

func _card(index: int) -> Button:
	var stage: Dictionary = Stages.ALL[index]
	var unlocked := Progress.is_unlocked(index)
	var playable := unlocked and Stages.is_built(index)
	var accent: Color = Look.STAGE_COLORS[index]
	var card := Button.new()
	# Larger text gets the height, and some of the picture's: there is no room for wider cards.
	card.custom_minimum_size = Vector2(CARD_SIZE.x, minf(CARD_SIZE.y * Settings.text_scale(), MAX_CARD_HEIGHT))
	card.disabled = not playable
	card.pressed.connect(SceneManager.start_game.bind(index))
	card.focus_entered.connect(_stand_on.bind(card))
	card.mouse_entered.connect(card.grab_focus)
	card.add_theme_stylebox_override("normal", Look.panel(Look.PANEL, accent if playable else Look.EDGE, 2, 14))
	card.add_theme_stylebox_override("hover", Look.panel(Look.PANEL.lightened(0.05), accent, 3, 14))
	card.add_theme_stylebox_override("pressed", Look.panel(Look.PANEL.lightened(0.1), accent, 3, 14))
	card.add_theme_stylebox_override("disabled", Look.panel(Look.PANEL if unlocked else Color("0c1519"), Look.EDGE if unlocked else Color("22353d"), 2, 14))
	var focus := Look.panel(Color.TRANSPARENT, Look.BONE, 2, 18)
	focus.set_expand_margin_all(5)
	card.add_theme_stylebox_override("focus", focus)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	margin.mouse_filter = MOUSE_FILTER_IGNORE  # clicks go to the button
	card.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	column.mouse_filter = MOUSE_FILTER_IGNORE
	margin.add_child(column)

	var picture := Look.picture("res://Assets/art/stages/%d.svg" % (index + 1), 190.0 / Settings.text_scale())
	picture.size_flags_horizontal = SIZE_SHRINK_CENTER
	if not unlocked:
		picture.modulate = Color(0.45, 0.5, 0.55, 0.45)
	column.add_child(picture)
	column.add_child(_label("%d. %s" % [index + 1, stage["title"]], 18, Look.BONE if unlocked else Look.DIM))
	column.add_child(_label(stage["about"], 14, Color("d5dcd8") if unlocked else Look.DIM.darkened(0.15)))

	var status := HBoxContainer.new()
	status.size_flags_vertical = SIZE_EXPAND | SIZE_SHRINK_END
	status.mouse_filter = MOUSE_FILTER_IGNORE
	var color := Look.MINT if playable else Look.BONE if unlocked else Look.DIM
	var icon := Look.picture("res://Assets/art/ui/icon_%s.svg" % ("play" if playable else "soon" if unlocked else "lock"), 16)
	icon.modulate = color
	status.add_child(icon)
	status.add_child(Look.label("Ready to play" if playable else "Coming soon" if unlocked else "Beat stage %d first" % index, 14, color))
	column.add_child(status)
	return card

func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Look.label(text, font_size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

# The hero stands on whichever stage is picked.
func _stand_on(card: Button) -> void:
	if _hero.get_parent() != null:
		_hero.get_parent().remove_child(_hero)
	_hero = HeroLook.new()
	_hero.position = Vector2(CARD_SIZE.x - 40.0, -27.0)
	card.add_child(_hero)

func _draw_trace() -> void:
	for i in range(cards.size() - 1, 0, -1):  # lit parts last, so they're on top
		var from := Rect2(cards[i - 1].position, cards[i - 1].size)
		var to := Rect2(cards[i].position, cards[i].size)
		var lit := Progress.is_unlocked(i)
		for lane: float in LANES:
			var route: PackedVector2Array
			if i % COLUMNS != 0:
				var y := from.get_center().y + lane
				route = [Vector2(from.end.x, y), Vector2(to.position.x, y)]
			else:  # down to the next row: out of the bottom, along the gap, in at the top
				var middle := (from.end.y + to.position.y) / 2.0 + lane
				var right := from.get_center().x + lane
				var left := to.get_center().x + lane
				route = [Vector2(right, from.end.y), Vector2(right, middle - 8.0), Vector2(right - 8.0, middle), Vector2(left + 8.0, middle), Vector2(left, middle + 8.0), Vector2(left, to.position.y)]
			_grid.draw_polyline(route, COPPER if lit else Color("294049"), 2.5, true)
