extends "res://Scripts/enemy.gd"

# The Calculus boss: a series that adds up. It sends out terms for the player to catch, and
# every one that's missed comes back as two. So missing more than half makes the next batch
# bigger, and the series diverges. Catching more than half makes it shrink. Once a whole
# batch is caught it converges, and for a while the boss can't move or protect itself.
# (Placeholder look.)

signal acted(what: String)  # terms, catch, add, converge or diverge

const Look := preload("res://Scripts/look.gd")
const EnemyShot := preload("res://Scripts/enemy_shot.gd")
const SeriesTerm := preload("res://Scripts/series_term.gd")

const FIRST_TERMS := 4
const MAX_TERMS := 12
const TERM_SECONDS := 5.0
const TERM_DISTANCE := [150.0, 230.0]  # from the boss
const START_DISTANCE := 430.0          # waits until the player can see it
const PAUSE_SECONDS := 1.2             # between batches
const CONVERGED_SECONDS := 6.0
const MOST_BLOCKED := 0.92              # share of damage, with as many terms as there can be
const LEAST_BLOCKED := 0.5

var sent := 0                          # terms in this batch, or in the next one while it pauses
var left := 0                          # of those, still out there
var converged_left := 0.0              # seconds it stays open
var _time := PAUSE_SECONDS             # until the batch is added up, or the next one goes out
var _out := false                      # whether a batch is out

func _ready() -> void:
	super()
	sent = FIRST_TERMS

func _physics_process(delta: float) -> void:
	super(delta)
	if _dead or _player == null:
		return
	if converged_left > 0.0:
		converged_left -= delta
		if converged_left <= 0.0:
			sent = FIRST_TERMS
			_time = PAUSE_SECONDS
			acted.emit("diverge")
	elif _out:
		_time -= delta
		if _time <= 0.0:
			_add_up()
	elif global_position.distance_to(_player.global_position) <= START_DISTANCE:
		_time -= delta
		if _time <= 0.0:
			_send_terms()
	queue_redraw()

func _wanted_velocity(direction: Vector2) -> Vector2:
	return Vector2.ZERO if converged_left > 0.0 else super(direction)

func _send_terms() -> void:
	_out = true
	_time = TERM_SECONDS
	left = sent
	var turn := randf() * TAU
	for i in sent:
		var term := SeriesTerm.new()
		term.position = global_position
		term.life = TERM_SECONDS
		term.target = global_position + Vector2.from_angle(turn + TAU * i / sent) * randf_range(TERM_DISTANCE[0], TERM_DISTANCE[1])
		term.caught.connect(_on_term_caught)
		term.add_to_group("series_terms")
		_projectiles().add_child(term)
	acted.emit("terms")

func _on_term_caught() -> void:
	if _dead or not _out:
		return
	left -= 1
	acted.emit("catch")
	if left == 0:
		_out = false
		converged_left = CONVERGED_SECONDS
		acted.emit("converge")

# Every missed term fires at the player, and comes back as two.
func _add_up() -> void:
	_out = false
	_time = PAUSE_SECONDS
	for term in get_tree().get_nodes_in_group("series_terms"):
		if not term.is_queued_for_deletion():
			var shot := EnemyShot.new()
			shot.position = term.position
			shot.velocity = term.global_position.direction_to(_player.global_position) * EnemyShot.SPEED
			_projectiles().add_child(shot)
			term.queue_free()
	sent = mini(left * 2, MAX_TERMS)
	left = 0
	acted.emit("add")

func _projectiles() -> Node:
	return _player.get_parent().get_node("Projectiles")

# 0 once it has converged, up to 1 with as many terms as there can be.
func divergence() -> float:
	return 0.0 if converged_left > 0.0 else float(sent) / MAX_TERMS

func blocked() -> float:
	return 0.0 if converged_left > 0.0 else lerpf(LEAST_BLOCKED, MOST_BLOCKED, divergence())

func take_damage(amount: int) -> void:
	super(maxi(roundi(amount * (1.0 - blocked())), 1))

func die() -> void:
	for term in get_tree().get_nodes_in_group("series_terms"):
		term.queue_free()
	super()

func status_text() -> String:
	if converged_left > 0.0:
		return "It converged! The sum has settled, so hit it now."
	if not _out:
		return "%d terms are coming. Run over them!" % sent
	return "%d of %d terms left. Each one you miss comes back as two!" % [left, sent]

# Rings that pile up with the terms, and fall together when it converges. (Drawn at its own scale.)
func _draw() -> void:
	var open := converged_left > 0.0
	draw_circle(Vector2.ZERO, 16.0, Look.INK)
	draw_circle(Vector2.ZERO, 6.0, Look.MINT if open else Look.HOT)
	for i in 4 if not open else 1:
		var lit := not open and i < ceili(divergence() * 4.0)
		draw_arc(Vector2.ZERO, 8.0 + i * 2.6, 0.4 * i, 0.4 * i + PI * 1.6, 28, Look.THREAT if lit else Look.DIM, 1.6)
