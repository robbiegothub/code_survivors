extends "res://Scripts/enemy.gd"

# The Linear Algebra boss, drawn as the two arrows of a 2x2 matrix. The first always points
# at the player. The second slowly turns to line up with it. The area between them is the
# determinant, and it's also the share of damage that gets through: none at all once the
# arrows line up and the matrix is singular.
#
# Every so often it squashes the enemies around it onto the line of its second arrow, and
# hits whatever is on that line.

signal acted(what: String)  # warn or squash

const EnemyShot := preload("res://Scripts/enemy_shot.gd")
const LineFlash := preload("res://Scripts/line_flash.gd")

const TURN_SPEED := 0.5           # radians per second; the player can circle faster
const SQUASH_SECONDS := 9.0
const WARN_SECONDS := 1.4         # the line shows, and the second arrow holds still
const SQUASH_RANGE := 420.0
const LINE_LENGTH := 620.0
const LINE_HALF_WIDTH := 42.0
const SQUASH_DAMAGE := 24
const SHOT_SECONDS := 2.8
const ARROW_LENGTH := 36.0

var first := 0.0                  # angles of the two arrows
var second := 0.0
var _squash_in := SQUASH_SECONDS
var _shoot_in := SHOT_SECONDS

func _physics_process(delta: float) -> void:
	super(delta)
	if _dead or _player == null:
		return
	first = global_position.angle_to_point(_player.global_position)
	var warned := _squash_in <= WARN_SECONDS
	_squash_in -= delta
	if not warned and _squash_in <= WARN_SECONDS:
		acted.emit("warn")
	if _squash_in > WARN_SECONDS:
		# Pointing the opposite way is on the same line too, so take the shorter turn.
		second += clampf(wrapf(first - second, -PI / 2.0, PI / 2.0), -TURN_SPEED * delta, TURN_SPEED * delta)
	elif _squash_in <= 0.0:
		_squash_in = SQUASH_SECONDS
		_squash()
	_shoot_in -= delta
	if _shoot_in <= 0.0:
		_shoot_in = SHOT_SECONDS
		_shoot()
	queue_redraw()

# How far the arrows are from lining up: 0 on one line, 1 at a right angle.
func determinant() -> float:
	return absf(sin(first - second))

func take_damage(amount: int) -> void:
	var through := roundi(amount * determinant())
	if through > 0:
		super(through)

func _squash() -> void:
	acted.emit("squash")
	var along := Vector2.from_angle(second)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		var offset: Vector2 = enemy.global_position - global_position
		if not enemy.is_boss and offset.length() <= SQUASH_RANGE:
			enemy.global_position = global_position + along * offset.dot(along)
	if is_on_line(_player.global_position):
		_player.take_damage(SQUASH_DAMAGE)
	var flash := LineFlash.new()
	flash.points = [global_position - along * LINE_LENGTH, global_position + along * LINE_LENGTH]
	flash.color = Color(1.0, 0.35, 0.35)
	flash.width = LINE_HALF_WIDTH * 2.0
	_player.get_parent().get_node("Projectiles").add_child(flash)

func is_on_line(point: Vector2) -> bool:
	var offset := point - global_position
	return absf(Vector2.from_angle(second).cross(offset)) <= LINE_HALF_WIDTH and offset.length() <= LINE_LENGTH

# Both ways along both arrows.
func _shoot() -> void:
	for angle in [first, first + PI, second, second + PI]:
		var shot := EnemyShot.new()
		shot.position = global_position
		shot.velocity = Vector2.from_angle(angle) * EnemyShot.SPEED
		_player.get_parent().get_node("Projectiles").add_child(shot)

func status_text() -> String:
	if _squash_in <= WARN_SECONDS:
		return "It's about to flatten everything onto one line. Get off it!"
	if determinant() < 0.2:
		return "Its arrows line up, so nothing gets through. Circle around it!"
	return "Determinant %.1f: %d%% of your damage gets through" % [determinant(), roundi(determinant() * 100.0)]

func _draw() -> void:
	var a := Vector2.from_angle(first) * ARROW_LENGTH
	var b := Vector2.from_angle(second) * ARROW_LENGTH
	if _squash_in <= WARN_SECONDS:
		var reach := Vector2.from_angle(second) * LINE_LENGTH / scale.x
		var glow := 0.18 + 0.3 * (1.0 - _squash_in / WARN_SECONDS)
		draw_line(-reach, reach, Color(1.0, 0.3, 0.3, glow), LINE_HALF_WIDTH * 2.0 / scale.x)
	if determinant() > 0.02:
		draw_colored_polygon([Vector2.ZERO, a, a + b, b], Color(1.0, 0.85, 0.4, 0.4))
	draw_circle(Vector2.ZERO, 15.0, Color(0.1, 0.05, 0.16))
	# Matrix brackets.
	for side in [-1.0, 1.0]:
		draw_polyline([Vector2(side * 6, -11), Vector2(side * 10, -11), Vector2(side * 10, 11), Vector2(side * 6, 11)], Color(0.9, 0.85, 1.0), 1.8)
	draw_line(Vector2.ZERO, a, Color(0.75, 0.65, 1.0), 2.4)
	draw_dashed_line(Vector2.ZERO, b, Color(0.4, 0.95, 0.75), 2.4, 4.0)
	for tip in [[a, Color(0.75, 0.65, 1.0)], [b, Color(0.4, 0.95, 0.75)]]:
		var forward: Vector2 = tip[0].normalized()
		draw_colored_polygon([tip[0] + forward * 6.0, tip[0] + forward.orthogonal() * 4.5, tip[0] - forward.orthogonal() * 4.5], tip[1])
