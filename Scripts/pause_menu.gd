extends CanvasLayer

const OptionsMenu := preload("res://Scripts/options_menu.gd")

@onready var resume_button: Button = $Buttons/ResumeButton
@onready var options_button: Button = $Buttons/OptionsButton
@onready var menu_button: Button = $Buttons/MenuButton
@onready var quit_button: Button = $Buttons/QuitButton

var _options: Control  # while they are open

func _init() -> void:
	# Must process while paused so we can resume the game
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("pausing_overlay")

func _ready() -> void:
	visible = false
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
	resume_button.grab_focus()  # so the keyboard works straight away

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
