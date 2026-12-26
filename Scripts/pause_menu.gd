extends CanvasLayer

const Look := preload("res://Scripts/look.gd")
const HeroLook := preload("res://Scripts/hero_look.gd")
const CONTROLS := [["W A S D", "Move"], ["B", "Weapon editor"], ["Esc", "Pause"]]

var _hero := HeroLook.new()

@onready var resume_button: Button = $Buttons/ResumeButton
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
	menu_button.pressed.connect(_on_menu_pressed)
	quit_button.pressed.connect(_on_quit_pressed)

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
	buttons.add_child(_hero)
	buttons.add_child(_controls())

	# It has feelings about where you're going.
	var moods := { resume_button: HeroLook.Mood.HAPPY, menu_button: HeroLook.Mood.UNSURE, quit_button: HeroLook.Mood.SAD }
	for button: Button in moods:
		button.focus_entered.connect(func() -> void: _hero.mood = moods[button])
		button.mouse_entered.connect(button.grab_focus)

func _controls() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 7)
	for control: Array in CONTROLS:
		var key := Look.label(control[0], 13)
		var style := Look.panel(Look.INK, Look.EDGE, 1, 4)
		style.corner_detail = 4
		style.content_margin_left = 6
		style.content_margin_right = 6
		key.add_theme_stylebox_override("normal", style)
		row.add_child(key)
		row.add_child(Look.label(control[1], 13, Look.DIM))
	return row
