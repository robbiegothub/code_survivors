extends Node

# Turns what happens in a run into sounds and music. It only listens to the rest of the game.

# What each action block sounds like. Blocks that leave something behind or raise a shield
# aren't here: those make a sound only if it worked.
const ACTIONS := {
	&"shoot_toward": &"shoot", &"shoot_k_nearest": &"shoot",
	&"broadcast": &"shoot_many", &"bell_curve": &"shoot_many",
	&"gradient_shot": &"shoot_homing", &"recursion": &"shoot_recursion",
	&"damage_area": &"blast", &"monte_carlo": &"blast_scatter",
	&"linked_list": &"chain", &"regression_line": &"beam", &"top_three": &"strike", &"prune": &"prune",
	&"sleep": &"freeze", &"memory_leak": &"leak", &"filter_nearby": &"push", &"group_by": &"pull",
	&"heal_self": &"heal", &"overclock": &"speed_up",
	&"boost_damage": &"power_up", &"pierce": &"power_up", &"train": &"power_up",
}
const HELPS_PLAYER := [&"heal_self", &"overclock", &"boost_damage", &"pierce", &"train"]  # no enemy needed
# A program's actions are heard one after another, so a loop sounds like a loop and
# threads sound together.
const STEP_SECONDS := 0.07
const MAX_STEPS := 8

const BOSS_SOUNDS := {
	"burst": &"boss_burst", "dash": &"boss_dash", "rewind": &"boss_rewind",
	"exit": &"exit_open", "broken": &"loop_broken",
}
const WIN_WAIT := 1.0  # after the boss goes down

const BreakpointMine := preload("res://Scripts/breakpoint_mine.gd")
const HelperBot := preload("res://Scripts/helper_bot.gd")

var _ended := false

@onready var _main := get_parent()
@onready var _spawner: Node = _main.get_node("Spawner")
@onready var _editor: CanvasLayer = _main.get_node("BlockEditor")

func _ready() -> void:
	var player: Node = _main.get_node("Player")
	player.took_damage.connect(Sound.play.bind(&"hurt"))
	player.shield_changed.connect(func(up: bool) -> void: Sound.play(&"shield_up" if up else &"shield_break"))
	player.leveled_up.connect(func(_level: int) -> void: Sound.play(&"level_up"))
	player.died.connect(_on_run_ended.bind(false))
	player.get_node("WeaponController").action_ran.connect(_on_action_ran)

	_main.get_node("Enemies").child_entered_tree.connect(_on_enemy_added)
	_main.get_node("Projectiles").child_entered_tree.connect(_on_projectile_added)
	_spawner.new_kind_arrived.connect(func(_kind: Dictionary) -> void: Sound.play(&"new_enemy"))
	var stage: Node = _main.get_node("Stage")
	stage.boss_warning.connect(_on_boss_warning)
	stage.boss_arrived.connect(_on_boss_arrived)
	stage.cleared.connect(_on_run_ended.bind(true))

	_main.get_node("LevelUpScreen").choice_selected.connect(func(_id: StringName) -> void: Sound.play(&"card_pick"))
	_connect_editor()
	var pause_menu: CanvasLayer = _main.get_node("PauseMenu")
	pause_menu.visibility_changed.connect(func() -> void:
		if pause_menu.visible:
			Sound.play(&"pause"))

	Sound.play_music(&"stage")

func _process(_delta: float) -> void:
	if Sound.music == &"stage":
		Sound.set_music_progress(_spawner.progress())

# === Fighting ===

# `step` is the action's place in its thread, starting from 1.
func _on_action_ran(type: StringName, step: int) -> void:
	if not ACTIONS.has(type) or step > MAX_STEPS:
		return
	if type in HELPS_PLAYER or not get_tree().get_nodes_in_group("enemies").is_empty():
		Sound.play(ACTIONS[type], (step - 1) * STEP_SECONDS)

func _on_projectile_added(node: Node) -> void:
	if node is Area2D:
		node.body_entered.connect(_on_shot_hit.bind(node))
	elif node is HelperBot:
		Sound.play(&"bot_out")
	elif node is BreakpointMine:
		Sound.play(&"mine_set")
		node.tree_exiting.connect(func() -> void:
			if node.is_queued_for_deletion():  # not when the whole run is closed
				Sound.play(&"blast"))

func _on_shot_hit(body: Node, shot: Area2D) -> void:
	if body.is_in_group("enemies"):
		Sound.play(&"blocked" if body.blocks_shot(shot.direction) else &"hit")

func _on_enemy_added(enemy: Node) -> void:
	enemy.died.connect(_on_enemy_died.bind(enemy))

func _on_enemy_died(enemy: Node) -> void:
	if not enemy.is_boss:  # bosses and their parts have their own sounds
		Sound.play(&"split" if enemy.get("copies_left") else &"kill")

# === The stage and its boss ===

func _on_boss_warning() -> void:
	Sound.play(&"boss_warning")
	Sound.stop_music(3.0)

func _on_boss_arrived(boss: Node2D) -> void:
	Sound.play(&"boss_arrive")
	Sound.play_music(&"boss", 0.5)
	if boss.has_signal("acted"):
		boss.acted.connect(_on_boss_acted)

# The Infinite Loop's music is exactly as long as its loop, and starts over with it.
func _on_boss_acted(what: String) -> void:
	if _ended:
		return
	if BOSS_SOUNDS.has(what):
		Sound.play(BOSS_SOUNDS[what])
	if what == "broken":
		Sound.play_music(&"boss_broken", 0.05)
	elif what == "loop":
		Sound.play_music(&"boss", 0.05)
		Sound.restart_music()

func _on_run_ended(won: bool) -> void:
	if _ended:
		return
	_ended = true
	Sound.stop_music(0.5)
	if won:
		Sound.play(&"boss_down")
		Sound.play(&"win", WIN_WAIT)
	else:
		Sound.play(&"lose")

# === The block editor ===

func _connect_editor() -> void:
	_editor.visibility_changed.connect(func() -> void:
		if _editor.visible:
			Sound.play(&"editor_open"))
	_editor.program_applied.connect(func(_program: WeaponProgram) -> void: Sound.play(&"editor_apply"))
	var graph: GraphEdit = _editor.graph
	graph.connection_request.connect(func(from: StringName, from_port: int, to: StringName, to_port: int) -> void:
		Sound.play(&"wire_on" if graph.is_node_connected(from, from_port, to, to_port) else &"wire_refused"))
	graph.disconnection_request.connect(func(_from: StringName, _from_port: int, _to: StringName, _to_port: int) -> void:
		Sound.play(&"wire_off"))
	graph.child_entered_tree.connect(_on_block_moved.bind(&"block_place"))
	graph.child_exiting_tree.connect(_on_block_moved.bind(&"block_remove"))

# The editor also rebuilds its blocks just before it opens; those don't count.
func _on_block_moved(node: Node, sound: StringName) -> void:
	if node is GraphNode and _editor.visible and is_inside_tree():
		Sound.play(sound)
