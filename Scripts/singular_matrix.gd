extends "res://Scripts/enemy.gd"

# The Linear Algebra boss, drawn as the two arrows of a 2x2 matrix. The first always points
# at the player. The second slowly turns to line up with it. The area between them is the
# determinant, and it's also the share of damage that gets through: none at all once the
# arrows line up and the matrix is singular.
#
# Every so often it squashes the enemies around it onto the line of its second arrow, and
# hits whatever is on that line.

signal acted(what: String)  # warn or squash

const Look := preload("res://Scripts/look.gd")
const VectorPuzzle := preload("res://Scripts/vector_puzzle.gd")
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
const ARROW_LENGTH := 42.0

var first := 0.0                  # angles of the two arrows
var second := 0.0
var _squash_in := SQUASH_SECONDS
var _shoot_in := SHOT_SECONDS
var _under := Node2D.new()

func _ready() -> void:
	super()
	_under.show_behind_parent = true
	_under.draw.connect(_draw_under)
	add_child(_under)
	move_child(_under, 0)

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
	flash.strip = true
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

func _process(_delta: float) -> void:
	_under.queue_redraw()

# Behind its body: the warning line, the area between the arrows and the arrows. (Drawn at its own scale.)
func _draw_under() -> void:
	var along := Vector2.from_angle(second)
	if _squash_in <= WARN_SECONDS:
		var reach := along * LINE_LENGTH / scale.x
		var side := along.orthogonal() * LINE_HALF_WIDTH / scale.x
		var near := 1.0 - _squash_in / WARN_SECONDS
		_under.draw_line(-reach, reach, Color(1.0, 0.25, 0.3, 0.18 + 0.3 * near), LINE_HALF_WIDTH * 2.0 / scale.x)
		for edge: Vector2 in [side, -side]:
			_under.draw_line(edge - reach, edge + reach, Color(Look.HOT, 0.4 + 0.6 * near), 1.0)
	var a := Vector2.from_angle(first) * ARROW_LENGTH
	var b := along * ARROW_LENGTH
	if determinant() > 0.02:
		_under.draw_colored_polygon([Vector2.ZERO, a, a + b, b], Color(Look.MINT, 0.32))
		_under.draw_polyline([a, a + b, b], Color(Look.MINT, 0.8), 0.7)
	VectorPuzzle.draw_arrow(_under, Vector2.ZERO, a, 0, 1.0 / scale.x * 1.5)
	# Where they overlap, the first still shows between the dashes of the second.
	VectorPuzzle.draw_arrow(_under, Vector2.ZERO, b, 1, 1.0 / scale.x * 1.5, 1.0, determinant() > 0.2 or a.dot(b) < 0.0)

# Its four cells light up with the share of damage that gets through.
func _draw() -> void:
	var sway: float = $Sprite2D.offset.y * $Sprite2D.scale.y
	for x: float in [-17.0, 4.0]:
		for y: float in [1.0, 18.0]:
			draw_rect(Rect2(Vector2(x, y) / scale.x + Vector2(0, sway), Vector2(13, 10) / scale.x), Color(Look.MINT, determinant()))
