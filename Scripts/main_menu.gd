extends Control

@onready var play_button: Button = $MenuContainer/PlayButton
@onready var quit_button: Button = $MenuContainer/QuitButton

func _ready() -> void:
	Sound.play_music(&"menu")
	play_button.pressed.connect(_on_play_pressed)
	quit_button.pressed.connect(_on_quit_pressed)

func _on_play_pressed() -> void:
	SceneManager.go_to_stages()

func _on_quit_pressed() -> void:
	SceneManager.quit_game()
