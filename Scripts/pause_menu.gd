extends CanvasLayer

const Look := preload("res://Scripts/look.gd")
const HeroLook := preload("res://Scripts/hero_look.gd")
const OptionsMenu := preload("res://Scripts/options_menu.gd")
const CONTROLS := [
	[[&"move_up", &"move_left", &"move_down", &"move_right"], "Move"],
	[[&"toggle_block_editor"], "Weapon editor"],
	[[&"pause"], "Pause"],
]

var _hero := HeroLook.new()
var _key_labels: Array[Label] = []  # one for each of CONTROLS
var _options: Control               # while they are open

@onready var resume_button: Button = $Buttons/ResumeButton
@onready var options_button: Button = $Buttons/OptionsButton
@onready var menu_button: Button = $Buttons/MenuButton
@onready var quit_button: Button = $Buttons/QuitButton

func _init() -> void:
	# Must process while paused so we can resume the game
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("pausing_overlay")

func _ready() -> void:
	visible = false
	_build_panel()
	resume_button.pressed.connect(_on_resume_pressed)
	options_button.pressed.connect(_on_options_pressed)
	menu_button.pressed.connect(_on_menu_pressed)
	quit_button.pressed.connect(_on_quit_pressed)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and Settings.pause_in_background and is_node_ready():
		if not visible and not SceneManager.is_overlay_open(self):
			_pause()

# Closing comes before the buttons get the key: Tab or an arrow can be the pause key too.
func _input(event: InputEvent) -> void:
	if visible and not is_instance_valid(_options) and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_resume()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		# Don't open over the level-up screen or the block editor
		if SceneManager.is_overlay_open(self):
			return
		toggle()

func toggle() -> void:
	if visible:
		_resume()
	else:
		_pause()

func _pause() -> void:
	get_tree().paused = true
	visible = true
	resume_button.grab_focus()

func _resume() -> void:
	get_tree().paused = false
	visible = false

func _on_resume_pressed() -> void:
	_resume()

func _on_options_pressed() -> void:
	_options = OptionsMenu.new()
	_options.closed.connect(options_button.grab_focus)
	add_child(_options)

func _on_menu_pressed() -> void:
	SceneManager.go_to_menu()

func _on_quit_pressed() -> void:
	SceneManager.quit_game()

# === Looks ===

func _build_panel() -> void:
	var buttons: VBoxContainer = $Buttons
	buttons.draw.connect(func() -> void:
		buttons.draw_style_box(Look.panel(Look.PANEL, Look.EDGE, 2, 20), Rect2(Vector2.ZERO, buttons.size).grow_individual(34, 26, 34, 22)))
	_hero.scale = Vector2.ONE * 1.5
	_hero.position = Vector2(140, -70)
	buttons.resized.connect(func() -> void: _hero.position.x = buttons.size.x / 2.0)  # wider with larger text
	buttons.add_child(_hero)
	buttons.add_child(_controls())
	Settings.changed.connect(_show_keys)
	_show_keys()

	# It has feelings about where you're going.
	var moods := { resume_button: HeroLook.Mood.HAPPY, options_button: HeroLook.Mood.NORMAL, menu_button: HeroLook.Mood.UNSURE, quit_button: HeroLook.Mood.SAD }
	for button: Button in moods:
		button.focus_entered.connect(func() -> void: _hero.mood = moods[button])
		button.mouse_entered.connect(button.grab_focus)

func _controls() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 7)
	for control: Array in CONTROLS:
		var key := Look.label("", 13)
		_key_labels.append(key)
		var style := Look.panel(Look.INK, Look.EDGE, 1, 4)
		style.corner_detail = 4
		style.content_margin_left = 6
		style.content_margin_right = 6
		key.add_theme_stylebox_override("normal", style)
		row.add_child(key)
		row.add_child(Look.label(control[1], 13, Look.DIM))
	return row

# The player can change the keys, so look them up.
func _show_keys() -> void:
	for i in CONTROLS.size():
		_key_labels[i].text = " ".join(CONTROLS[i][0].map(Settings.first_key_name))
