extends Node2D

const Pretrained := preload("res://Scripts/pretrained.gd")

@onready var level_up_screen: CanvasLayer = $LevelUpScreen
@onready var block_editor: CanvasLayer = $BlockEditor
@onready var hud: Control = $Hud/HUD
@onready var stage: Node = $Stage
@onready var end_screen: CanvasLayer = $EndScreen

const DEATH_PAUSE := 1.0         # seconds between dying and the end screen
const CLEARED_PAUSE := 1.5       # long enough to see the boss go

var run_time: float = 0.0        # seconds played this run; stops while the game is paused
var _pending_level_ups: int = 0  # levels gained whose upgrade hasn't been picked yet
var _ended := false              # won or lost; whichever comes first decides
var _has_new_gear := false       # picked something the editor is needed for

func _ready() -> void:
	# Fresh run: re-lock all blocks down to the starters.
	BlockCatalog.reset()

	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		push_error("Main couldn't find the player!")
		return

	# Starting past the first stage: catch up with what a carried run would have by now.
	if SceneManager.stage_index > 0:
		player.start_at_level(Pretrained.start_level(SceneManager.stage_index))
		stage.begin(SceneManager.stage_index)  # so goals count from this level
		level_up_screen.show_choices(Pretrained.cards(SceneManager.stage_index), Pretrained.heading(SceneManager.stage_index))

	player.leveled_up.connect(_on_player_leveled_up.bind(player))
	level_up_screen.choice_selected.connect(_on_choice_selected.bind(player))

	player.died.connect(_end_run.bind(false, player))
	stage.cleared.connect(_end_run.bind(true, player))
	$Spawner.new_kind_arrived.connect(func(kind: Dictionary) -> void:
		hud.show_banner("New: %s" % kind["name"], kind["hint"]))
	stage.said.connect(hud.show_banner.bind(hud.Look.MINT))
	$Puzzle.said.connect(hud.show_banner.bind(hud.Look.MINT))  # good news, so not in a threat's red
	end_screen.continue_pressed.connect(_continue_run.bind(player))
	stage.boss_warning.connect(func() -> void:
		hud.show_banner("WARNING: %s" % stage.data["boss"]["name"], stage.data["boss"]["hint"]))
	stage.boss_arrived.connect(func(boss: Node2D) -> void:
		hud.show_boss(boss, stage.data["boss"]["name"]))

	# Hand the block editor a reference to the weapon controller so it can read and
	# overwrite the running weapon program. Toggled with "toggle_block_editor" (B).
	var weapon_controller := player.get_node("WeaponController")
	block_editor.setup(weapon_controller)

func _process(delta: float) -> void:
	run_time += delta
	hud.show_time(run_time)
	var goal: String = stage.goal_text() if stage.state == stage.State.GOAL else ""
	hud.curve.spawner = $Spawner if goal != "" and stage.data["pacing"].has("curve") else null
	hud.show_goal("%s, %s" % [goal, hud.curve.slope_text()] if hud.curve.visible else goal)

func _end_run(won: bool, player: Node) -> void:
	if _ended:
		return
	_ended = true
	# Take the numbers now: the game keeps moving for a moment.
	var next: int = SceneManager.stage_index + 1
	var unlocked := won and Progress.unlock(next)
	var result := [won, stage.data, run_time, player.kill_count, player.current_level, next, unlocked]
	_close_overlays()  # e.g. a level-up from the same kill
	if won:
		for threat in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("enemy_shots"):
			if threat.is_in_group("enemies"):
				$Effects.fall_apart(threat)
			threat.queue_free()
		$Spawner.set_process(false)
	await get_tree().create_timer(CLEARED_PAUSE if won else DEATH_PAUSE).timeout
	_close_overlays()
	end_screen.show_result.callv(result)

# Take this run, with everything in it, into the next stage.
func _continue_run(player: Node) -> void:
	SceneManager.stage_index += 1
	for leftover in $Projectiles.get_children():
		leftover.queue_free()
	player.heal(player.max_health)
	hud.hide_boss()
	hud.show_banner("Stage %d: %s" % [SceneManager.stage_index + 1, stage.Stages.ALL[SceneManager.stage_index]["title"]],
		stage.Stages.ALL[SceneManager.stage_index]["about"])
	stage.begin(SceneManager.stage_index)
	_ended = false
	get_tree().paused = false
	# Levels gained from the last boss, whose cards were held back by the end screen.
	if _pending_level_ups > 0:
		_offer_grants()

func _close_overlays() -> void:
	for overlay in [level_up_screen, block_editor, $PauseMenu]:
		overlay.visible = false
	get_tree().paused = false

func _on_player_leveled_up(_new_level: int, _player: Node) -> void:
	if _ended:
		return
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

func _on_choice_selected(choice_id: StringName, player: Node) -> void:
	if Pretrained.MODELS.has(choice_id):
		player.get_node("WeaponController").set_program(Pretrained.load_model(choice_id, SceneManager.stage_index))
		block_editor.open()  # a look at how it's built
		return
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
