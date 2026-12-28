extends Node

signal new_kind_arrived(kind: Dictionary)

# Sends in enemies. How many and how tough depends only on how long the stage has been
# running, never on the player's level, so a stage is the same challenge whether the
# player carried a run into it or started there. Leveling up is purely a reward.

@export var enemy_scene: PackedScene

@export var max_alive: int = 150               # keeps crowds readable and the game smooth

const PACING_SECONDS := 600.0  # a stage reaches its hardest after this long
const EDGE_MARGIN := 50.0      # how far outside the screen enemies appear
const LEFT_BEHIND := 1.6       # beyond this many half-screens, an enemy comes back in at the edge

var stage_time: float = 0.0
var kinds: Array = []          # what joins the basic enemy; see stages.gd
var pacing := {}               # see stages.gd
var _kinds_seen := {}
var crowd: float = 1.0         # share of the usual number of enemies to send
var sent := 0                  # how many have come since the stage began
var _due: float = 1.0          # enemies owed; one is sent for each whole number
var _player: Node2D
var _enemies_container: Node2D

func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player")
	_enemies_container = get_parent().get_node("Enemies")

# Start over for a new stage.
func begin(stage: Dictionary) -> void:
	kinds = stage["enemies"]
	pacing = stage["pacing"]
	stage_time = 0.0
	crowd = 1.0
	sent = 0
	_due = 1.0
	_kinds_seen.clear()
	set_process(true)

func _process(delta: float) -> void:
	if _player == null or enemy_scene == null:
		return
	stage_time += delta
	_due += spawns_per_second() * delta
	while _due >= 1.0:
		if _enemies_container.get_child_count() < max_alive:
			_due -= _spawn_enemy()
		else:
			_due -= 1.0
	_bring_back_stragglers()

# 0 at the start of the stage, 1 at the end of it and after.
func progress() -> float:
	return clampf(stage_time / PACING_SECONDS, 0.0, 1.0)

func spawns_per_second() -> float:
	return (_paced("spawns") if boss_time() else rate_at(stage_time)) * crowd

# Fewer enemies come while there's a boss, and no more waves.
func boss_time() -> bool:
	return crowd < 1.0

# How many enemies per second the stage sends at this moment. In waves, if it has a curve:
# they start low, and even out to the same number as without one.
func rate_at(seconds: float) -> float:
	var rate := lerpf(pacing["spawns"][0], pacing["spawns"][1], clampf(seconds / PACING_SECONDS, 0.0, 1.0))
	if pacing.has("curve"):
		rate *= 1.0 - pacing["curve"]["swing"] * cos(TAU * seconds / pacing["curve"]["seconds"])
	return rate

func _paced(what: String) -> float:
	return lerpf(pacing[what][0], pacing[what][1], progress())

# Returns how much of the spawn budget it used up.
func _spawn_enemy() -> float:
	var kind := _pick_kind()
	if kind.is_empty():
		add_enemy(enemy_scene, edge_position())
		return 1.0
	var at := edge_position()
	add_enemy(load(kind["scene"]), at)
	if kind.get("pair", false):
		add_enemy(load(kind["scene"]), 2.0 * _screen_center() - at)
	if not _kinds_seen.has(kind["name"]):
		_kinds_seen[kind["name"]] = true
		new_kind_arrived.emit(kind)
	return kind["cost"]

# One of `kinds` that has joined by now, or {} for the basic enemy.
func _pick_kind() -> Dictionary:
	var roll := randf()
	for kind in kinds:
		if stage_time >= kind["from"]:
			roll -= kind["share"]
			if roll < 0.0:
				return kind
	return {}

func add_enemy(scene: PackedScene, at: Vector2) -> void:
	var enemy := scene.instantiate()
	enemy.position = at
	enemy.max_health = int(enemy.max_health * _paced("health"))
	enemy.speed *= _paced("speed")
	_enemies_container.add_child(enemy)
	sent += 1

# The player can outrun enemies. Ones left far behind would fill up max_alive for nothing.
func _bring_back_stragglers() -> void:
	var limit := _half_screen() * LEFT_BEHIND
	for enemy in _enemies_container.get_children():
		var offset: Vector2 = (enemy.global_position - _player.global_position).abs()
		if offset.x > limit.x or offset.y > limit.y:
			enemy.global_position = edge_position()

# A point just out of sight, on any side, at any window shape.
func edge_position() -> Vector2:
	var half := _half_screen() + Vector2.ONE * EDGE_MARGIN
	var along := randf_range(-1.0, 1.0)
	var side := 1.0 if randf() < 0.5 else -1.0
	# Longer edges get more enemies, so they come evenly from all around.
	if randf() < half.x / (half.x + half.y):
		return _screen_center() + Vector2(along * half.x, side * half.y)
	return _screen_center() + Vector2(side * half.x, along * half.y)

# Not quite where the player is: the camera trails behind them.
func _screen_center() -> Vector2:
	return _player.global_position + _player.get_node("Camera2D").offset

func _half_screen() -> Vector2:
	return get_viewport().get_visible_rect().size / 2.0
