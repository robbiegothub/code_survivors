extends Node2D

@onready var level_up_screen: CanvasLayer = $LevelUpScreen
@onready var block_editor: CanvasLayer = $BlockEditor
@onready var hud: Control = $Hud/HUD

var run_time: float = 0.0        # seconds played this run; stops while the game is paused
var _pending_level_ups: int = 0  # levels gained whose upgrade hasn't been picked yet
var _has_new_gear := false       # picked something the editor is needed for

func _ready() -> void:
	# Fresh run: re-lock all blocks down to the starters.
	BlockCatalog.reset()

	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		push_error("Main couldn't find the player!")
		return

	player.leveled_up.connect(_on_player_leveled_up.bind(player))
	level_up_screen.choice_selected.connect(_on_choice_selected.bind(player))

	# Hand the block editor a reference to the weapon controller so it can read and
	# overwrite the running weapon program. Toggled with "toggle_block_editor" (B).
	var weapon_controller := player.get_node("WeaponController")
	block_editor.setup(weapon_controller)

func _process(delta: float) -> void:
	run_time += delta
	hud.show_time(run_time)

func _on_player_leveled_up(_new_level: int, _player: Node) -> void:
	# Several levels can land in one frame (e.g. an area kill); each gets its own pick.
	_pending_level_ups += 1
	if _pending_level_ups == 1:
		_offer_grants()

func _offer_grants() -> void:
	# Offer three random grants: blocks (+1 each, one-time-use) or upgrades.
	var grants := BlockCatalog.get_random_grants(3)
	if grants.is_empty():
		_pending_level_ups = 0
		return
	level_up_screen.show_choices(grants)

func _on_choice_selected(choice_id: StringName, _player: Node) -> void:
	BlockCatalog.apply_grant(choice_id)
	if not BlockCatalog.Upgrades.ALL.has(choice_id):
		_has_new_gear = true
	_pending_level_ups -= 1
	if _pending_level_ups > 0:
		_offer_grants()
		return
	# Drop the player straight into the editor so they can wire up their new gear.
	# Character upgrades already work, so get back to the action after those.
	if _has_new_gear:
		_has_new_gear = false
		block_editor.open()
