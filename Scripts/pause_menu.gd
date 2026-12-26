extends CanvasLayer

@onready var resume_button: Button = $Buttons/ResumeButton
@onready var menu_button: Button = $Buttons/MenuButton
@onready var quit_button: Button = $Buttons/QuitButton

func _init() -> void:
	# Must process while paused so we can resume the game
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("pausing_overlay")

func _ready() -> void:
	visible = false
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

func _resume() -> void:
	get_tree().paused = false
	visible = false

func _on_resume_pressed() -> void:
	_resume()

func _on_menu_pressed() -> void:
	SceneManager.go_to_menu()

func _on_quit_pressed() -> void:
	SceneManager.quit_game()
