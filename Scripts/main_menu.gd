extends Control

const OptionsMenu := preload("res://Scripts/options_menu.gd")

@onready var play_button: Button = $MenuContainer/PlayButton
@onready var options_button: Button = $MenuContainer/OptionsButton
@onready var quit_button: Button = $MenuContainer/QuitButton

func _ready() -> void:
	play_button.pressed.connect(_on_play_pressed)
	options_button.pressed.connect(_on_options_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	play_button.grab_focus()  # so the keyboard works straight away

func _on_play_pressed() -> void:
	SceneManager.go_to_stages()

func _on_options_pressed() -> void:
	var options := OptionsMenu.new()
	options.closed.connect(_on_options_closed)
	add_child(options)
	$MenuContainer.hide()  # or Tab could reach the buttons behind the options

func _on_options_closed() -> void:
	$MenuContainer.show()
	options_button.grab_focus()

func _on_quit_pressed() -> void:
	SceneManager.quit_game()
