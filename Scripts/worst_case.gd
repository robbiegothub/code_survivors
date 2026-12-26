extends "res://Scripts/enemy.gd"

# The Algorithms boss. Its input size, n, is the number of other enemies alive. The bigger
# n is, the more damage it blocks and the more it shoots, and it keeps adding to its input.
# Keeping n small is what makes it beatable.

signal acted(what: String)  # input

const SHUT := preload("res://Assets/art/worst_case.svg")
const OPEN := preload("res://Assets/art/worst_case_open.svg")
const BAR := preload("res://Assets/art/worst_case_bar.svg")
const EnemyShot := preload("res://Scripts/enemy_shot.gd")

const SMALL_N := 4               # up to here it blocks nothing
const FULL_N := 28               # from here it blocks the most it can
const MAX_BLOCKED := 0.8
const INPUT_SECONDS := 11.0
const INPUT_ADDED := 7
const INPUT_DISTANCE := 150.0
const BURST_SECONDS := 4.0
const MAX_SHOTS := 18

var _shown := 0.0                # how high the bars are drawn, catching up with blocked()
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

# Bars climb out of it as n grows, like the graph of a slow algorithm. With a small input
# its front opens, and the glowing core shows that it can be hurt. (Drawn at its own scale.)
func _draw() -> void:
	var share := blocked() / MAX_BLOCKED
	_shown = lerpf(_shown, share, 0.08)
	$Sprite2D.texture = OPEN if share == 0.0 else SHUT
	var sway: float = $Sprite2D.offset.y * $Sprite2D.scale.y
	for i in 5:
		var tall := 5.0 + (i + 1) * (i + 1) / 25.0 * (10.0 + 72.0 * _shown)
		var size := Vector2(16.0, tall + 2.0)
		var at := Vector2(-42.0 + i * 17.0, -8.0 - size.y) / scale.x + Vector2(0, sway)
		draw_texture_rect_region(BAR, Rect2(at, size / scale.x), Rect2(Vector2(8, 8), size * 4.0), Color.WHITE.lerp(Color(1.25, 1.1, 1.0), _shown))
