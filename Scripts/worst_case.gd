extends "res://Scripts/enemy.gd"

# The Algorithms boss. Its input size, n, is the number of other enemies alive. The bigger
# n is, the more damage it blocks and the more it shoots, and it keeps adding to its input.
# Keeping n small is what makes it beatable.

signal acted(what: String)  # input

const EnemyShot := preload("res://Scripts/enemy_shot.gd")

const SMALL_N := 4               # up to here it blocks nothing
const FULL_N := 28               # from here it blocks the most it can
const MAX_BLOCKED := 0.8
const INPUT_SECONDS := 11.0
const INPUT_ADDED := 7
const INPUT_DISTANCE := 150.0
const BURST_SECONDS := 4.0
const MAX_SHOTS := 18

var _input_in := 3.0
var _burst_in := BURST_SECONDS

func _physics_process(delta: float) -> void:
	super(delta)
	if _dead:
		return
	_input_in -= delta
	if _input_in <= 0.0:
		_input_in = INPUT_SECONDS
		_add_input()
	_burst_in -= delta
	if _burst_in <= 0.0:
		_burst_in = BURST_SECONDS
		_burst()
	queue_redraw()

func input_size() -> int:
	return get_tree().get_nodes_in_group("enemies").size() - 1

# Share of damage blocked right now.
func blocked() -> float:
	return clampf(inverse_lerp(SMALL_N, FULL_N, input_size()), 0.0, 1.0) * MAX_BLOCKED

func take_damage(amount: int) -> void:
	super(maxi(roundi(amount * (1.0 - blocked())), 1))

func _add_input() -> void:
	var spawner := _player.get_parent().get_node("Spawner")
	for i in INPUT_ADDED:
		spawner.add_enemy(spawner.enemy_scene, global_position + Vector2.from_angle(TAU * i / INPUT_ADDED) * INPUT_DISTANCE)
	acted.emit("input")

func _burst() -> void:
	var shots := mini(6 + input_size() / 3, MAX_SHOTS)
	for i in shots:
		var shot := EnemyShot.new()
		shot.position = global_position
		shot.velocity = Vector2.from_angle(TAU * i / shots) * EnemyShot.SPEED
		_player.get_parent().get_node("Projectiles").add_child(shot)

func status_text() -> String:
	if blocked() == 0.0:
		return "n = %d. The input is small: hit it now!" % input_size()
	return "n = %d, so it blocks %d%% of damage. Clear the crowd!" % [input_size(), roundi(blocked() * 100.0)]

# Bars that climb with n, like the graph of a slow algorithm.
func _draw() -> void:
	draw_circle(Vector2.ZERO, 17.0, Color(0.15, 0.04, 0.04))
	draw_circle(Vector2.ZERO, 15.5, Color(0.35, 0.1, 0.12))
	var share := blocked() / MAX_BLOCKED
	for i in 5:
		var height := 2.0 + (i + 1) * (i + 1) * 0.7 * (0.25 + 0.75 * share)
		draw_rect(Rect2(-10.5 + i * 4.3, 9.0 - height, 3.4, height), Color(1.0, 0.8, 0.3).lerp(Color(1.0, 0.25, 0.25), share))
