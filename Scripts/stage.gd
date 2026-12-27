extends Node

# Runs one stage: goal -> warning -> boss -> cleared. What each stage asks for is in
# stages.gd; showing it is up to the HUD and main.gd.

signal boss_warning
signal boss_arrived(boss: Node2D)
signal cleared
signal said(title: String, hint: String)

const Stages := preload("res://Scripts/stages.gd")
const WARNING_SECONDS := 4.0
const CROWD_DURING_BOSS := 0.25  # share of the usual enemies, so the boss gets the attention
const BOSS_SCALE := 3.0

enum State { GOAL, WARNING, BOSS, CLEARED }

var data: Dictionary
var state := State.GOAL
var _warning_left := 0.0
var _kills_at_start := 0
var _level_at_start := 1
var _notes_said := 0

@onready var _player: Node2D = get_tree().get_first_node_in_group("player")
@onready var _spawner: Node = get_parent().get_node("Spawner")
@onready var _enemies: Node2D = get_parent().get_node("Enemies")
@onready var _puzzle: Node2D = get_parent().get_node("Puzzle")

func _ready() -> void:
	begin(SceneManager.stage_index)

# Start a stage, whether the run is new or carried on from the last one.
func begin(index: int) -> void:
	data = Stages.ALL[index]
	state = State.GOAL
	BlockCatalog.stage = index
	_kills_at_start = _player.kill_count
	_level_at_start = _player.current_level
	_notes_said = 0
	_spawner.begin(data)
	_puzzle.begin(data.get("puzzle", []))

func _process(delta: float) -> void:
	match state:
		State.GOAL:
			_say_notes()
			if goal_value() >= data["amount"]:
				state = State.WARNING
				_warning_left = WARNING_SECONDS
				boss_warning.emit()
		State.WARNING:
			_warning_left -= delta
			if _warning_left <= 0.0:
				_send_boss()

# What the stage explains along the way; see stages.gd.
func _say_notes() -> void:
	var notes: Array = data.get("notes", [])
	if _notes_said < notes.size() and _spawner.stage_time >= notes[_notes_said]["from"]:
		var note: Dictionary = notes[_notes_said]
		_notes_said += 1
		said.emit(note["title"].format({ "sent": _spawner.sent }), note["hint"])

func goal_value() -> float:
	match data["goal"]:
		"kills": return _player.kill_count - _kills_at_start
		"levels": return _player.current_level - _level_at_start
		"puzzle": return _puzzle.solved
		_: return _spawner.stage_time

func goal_text() -> String:
	if data["goal"] == "puzzle":
		return _puzzle.goal_text()
	var boss: String = data["boss"]["name"]
	if data["goal"] == "time":
		var left := maxi(ceili(data["amount"] - goal_value()), 0)
		return "%s arrives in %02d:%02d" % [boss, left / 60, left % 60]
	return "%s until %s: %d / %d" % [String(data["goal"]).capitalize(), boss, goal_value(), data["amount"]]

func _send_boss() -> void:
	state = State.BOSS
	_spawner.crowd = CROWD_DURING_BOSS
	var boss: Node2D = load(data["boss"]["scene"]).instantiate()
	boss.make_boss(data["boss"]["health"], BOSS_SCALE)
	boss.position = _spawner.edge_position()
	boss.died.connect(_on_boss_died)
	_enemies.add_child(boss)
	boss_arrived.emit(boss)

func _on_boss_died() -> void:
	state = State.CLEARED
	cleared.emit()
