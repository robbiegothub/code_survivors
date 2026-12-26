extends Control

# The title and the menu are one keyboard. Its Enter key is missing: the hero is wearing it.

const Look := preload("res://Scripts/look.gd")
const Backdrop := preload("res://Scripts/backdrop.gd")
const HeroLook := preload("res://Scripts/hero_look.gd")
const OptionsMenu := preload("res://Scripts/options_menu.gd")
const SOCKET := preload("res://Assets/art/ui/socket.svg")

const KEY_SIZE := Vector2(72, 72)
const GAP := 7
const ROWS := ["CODE", "SURVIVORS"]
const SPARE_KEYS := ["event", "control", "value", "operator", "sensor", "verb"]  # the block editor's symbols

var _hero := HeroLook.new()

@onready var play_button: Button = $MenuContainer/Keys/PlayButton
@onready var options_button: Button = $MenuContainer/Keys/OptionsButton
@onready var quit_button: Button = $MenuContainer/Keys/QuitButton
@onready var _keyboard: VBoxContainer = $MenuContainer

func _ready() -> void:
	Sound.play_music(&"menu")
	var backdrop := Backdrop.new()
	add_child(backdrop)
	move_child(backdrop, 0)

	_keyboard.draw.connect(_draw_case)
	for i in ROWS.size():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", GAP)
		row.mouse_filter = MOUSE_FILTER_IGNORE
		for letter: String in ROWS[i]:
			row.add_child(_letter_key(letter))
		_keyboard.add_child(row)
		_keyboard.move_child(row, i)
	for symbol: String in SPARE_KEYS:
		var key := Button.new()
		key.icon = load("res://Assets/art/ui/icon_%s.svg" % symbol)
		key.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key.custom_minimum_size = KEY_SIZE
		key.focus_mode = FOCUS_NONE
		key.mouse_filter = MOUSE_FILTER_IGNORE
		key.add_theme_constant_override("icon_max_width", 24)
		key.add_theme_color_override("icon_normal_color", Color(Look.DIM, 0.75))
		_keyboard.get_child(0).add_child(key)
	var socket := Look.picture(SOCKET.resource_path, KEY_SIZE.x)
	_keyboard.get_child(1).add_child(socket)
	_hero.scale = Vector2.ONE * 1.75
	socket.add_child(_hero)
	_hero.position = Vector2(126, 16)
	_hero.looking = Vector2(-1.0, 0.4)

	for button: Button in [play_button, options_button, quit_button]:
		button.focus_entered.connect(_on_choice.bind(button))
		button.mouse_entered.connect(_on_choice.bind(button))
	play_button.pressed.connect(_on_play_pressed)
	options_button.pressed.connect(_on_options_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	play_button.grab_focus()

func _letter_key(letter: String) -> Button:
	var key := Button.new()
	key.theme_type_variation = "LightKey"
	key.text = letter
	key.custom_minimum_size = KEY_SIZE
	key.focus_mode = FOCUS_NONE
	key.mouse_filter = MOUSE_FILTER_IGNORE
	key.add_theme_font_override("font", Look.bold())
	key.add_theme_font_size_override("font_size", 30)
	return key

# How the hero feels about it.
func _on_choice(button: Button) -> void:
	_hero.mood = HeroLook.Mood.HAPPY if button == play_button else HeroLook.Mood.SAD if button == quit_button else HeroLook.Mood.NORMAL

func _draw_case() -> void:
	var case := Rect2(Vector2.ZERO, _keyboard.size).grow_individual(26, 24, 26, 28)
	_keyboard.draw_style_box(Look.panel(Look.INK, Look.INK, 0, 26), Rect2(case.position + Vector2(0, 10), case.size))
	_keyboard.draw_style_box(Look.panel(Color("16252c"), Look.EDGE, 2, 24), case)

func _on_play_pressed() -> void:
	SceneManager.go_to_stages()

func _on_options_pressed() -> void:
	var options := OptionsMenu.new()
	options.closed.connect(_on_options_closed)
	add_child(options)
	_keyboard.hide()  # or Tab could reach the buttons behind the options

func _on_options_closed() -> void:
	_keyboard.show()
	options_button.grab_focus()

func _on_quit_pressed() -> void:
	SceneManager.quit_game()
