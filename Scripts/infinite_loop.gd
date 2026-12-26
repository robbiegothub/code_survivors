extends "res://Scripts/enemy.gd"

# The Coding boss. It repeats the same steps forever, and heals back to where it was at
# the end of every loop. Partway through, an exit condition lights up and circles it;
# destroying that breaks the loop, which stuns it and makes the damage so far stick.

signal acted(what: String)  # loop, burst, dash, exit, rewind or broken

const ExitCondition := preload("res://Scenes/exit_condition.tscn")
const EnemyShot := preload("res://Scripts/enemy_shot.gd")

const LOOP_SECONDS := 12.0
const EXIT_OPENS := 3.0
const BROKEN_SECONDS := 8.0
const BROKEN_DAMAGE := 1.5
const STEPS := [[1.5, "burst"], [4.5, "dash"], [7.0, "burst"], [9.5, "dash"]]  # same every loop
const START_DISTANCE := 330.0     # comes in quickly, and starts looping once it's this close
const APPROACH_SPEED := 260.0
const EXIT_DISTANCE := 110.0
const EXIT_TURN_SPEED := 0.7
const BURST_SHOTS := 10
const DASH_WINDUP := 0.6
const DASH_SECONDS := 0.45
const DASH_SPEED := 520.0

var loops := 0
var broken_left := 0.0
var _started := false
var _loop_time := 0.0
var _steps_done := 0
var _loop_start_health := 0
var _exit: Node2D
var _exit_angle := 0.0
var _dash_time := 0.0             # counts down through the windup, then the dash
var _dash_direction := Vector2.ZERO

func _ready() -> void:
	super()
	_loop_start_health = current_health

func _physics_process(delta: float) -> void:
	super(delta)
	_dash_time = maxf(_dash_time - delta, 0.0)
	if broken_left > 0.0:
		broken_left -= delta
		if broken_left <= 0.0:
			_begin_loop()
	elif _started:
		_run_loop(delta)
	elif global_position.distance_to(_player.global_position) < START_DISTANCE:
		_started = true
		_begin_loop()
	queue_redraw()

func _run_loop(delta: float) -> void:
	_loop_time += delta
	while _steps_done < STEPS.size() and _loop_time >= STEPS[_steps_done][0]:
		if STEPS[_steps_done][1] == "burst":
			_burst()
		else:
			_dash_time = DASH_WINDUP + DASH_SECONDS
			_dash_direction = global_position.direction_to(_player.global_position)
		acted.emit(STEPS[_steps_done][1])
		_steps_done += 1
	if _loop_time >= EXIT_OPENS and _exit == null:
		_open_exit()
	if _exit != null:
		_exit_angle += EXIT_TURN_SPEED * delta
		_exit.global_position = global_position + Vector2.from_angle(_exit_angle) * EXIT_DISTANCE
	if _loop_time >= LOOP_SECONDS:
		current_health = _loop_start_health
		acted.emit("rewind")
		_begin_loop()

func _begin_loop() -> void:
	loops += 1
	acted.emit("loop")
	_loop_time = 0.0
	_steps_done = 0
	_loop_start_health = current_health
	_close_exit()

# On the player's side, so there's time to reach it.
func _open_exit() -> void:
	_exit_angle = (_player.global_position - global_position).angle() + randf_range(-1.2, 1.2)
	_exit = ExitCondition.instantiate()
	_exit.position = position + Vector2.from_angle(_exit_angle) * EXIT_DISTANCE
	_exit.died.connect(_break_loop)
	get_parent().add_child(_exit)
	acted.emit("exit")

func _close_exit() -> void:
	if _exit != null:
		_exit.queue_free()
		_exit.remove_from_group("enemies")
		_exit = null

func _break_loop() -> void:
	_exit = null
	_dash_time = 0.0
	broken_left = BROKEN_SECONDS
	acted.emit("broken")

func _burst() -> void:
	for i in BURST_SHOTS:
		var shot := EnemyShot.new()
		shot.position = global_position
		shot.velocity = Vector2.from_angle(TAU * i / BURST_SHOTS) * EnemyShot.SPEED
		_player.get_parent().get_node("Projectiles").add_child(shot)

func _wanted_velocity(direction: Vector2) -> Vector2:
	if broken_left > 0.0:
		return Vector2.ZERO
	if _dash_time > DASH_SECONDS:
		return Vector2.ZERO
	if _dash_time > 0.0:
		return _dash_direction * DASH_SPEED
	return direction * (speed if _started else APPROACH_SPEED)

# An infinite loop never finishes, so it can't be finished off until it's broken.
func take_damage(amount: int) -> void:
	if broken_left > 0.0:
		super(int(amount * BROKEN_DAMAGE))
	else:
		super(mini(amount, current_health - 1))

func die() -> void:
	super()
	_close_exit()

func status_text() -> String:
	if broken_left > 0.0:
		return "Loop broken! Hit it now: %ds" % ceili(broken_left)
	if not _started:
		return ""
	var left := ceili(LOOP_SECONDS - _loop_time)
	return "Loop %d heals it in %ds. %s" % [loops, left, "Destroy the green exit!" if _exit != null else ""]

# Drawn at the boss's own scale, so these numbers are small.
func _draw() -> void:
	var broken := broken_left > 0.0
	var ink := Color(0.12, 0.05, 0.2)
	var color := Color(0.6, 0.6, 0.65) if broken else Color(0.75, 0.4, 1.0)
	var turn := TAU * _loop_time / LOOP_SECONDS
	var arc := TAU * (0.6 if broken else 0.88)
	draw_circle(Vector2.ZERO, 17.0, Color(ink, 0.35))
	draw_arc(Vector2.ZERO, 12.0, turn, turn + arc, 40, ink, 8.0)
	draw_arc(Vector2.ZERO, 12.0, turn, turn + arc, 40, color, 5.0)
	# Arrowhead: round and round it goes.
	var tip := Vector2.from_angle(turn + arc)
	var ahead := tip.orthogonal() * -1.0
	draw_colored_polygon([tip * 12.0 + ahead * 6.0, tip * 18.0 - ahead, tip * 6.0 - ahead], ink if broken else Color.WHITE)
	if _dash_time > DASH_SECONDS:
		draw_line(Vector2.ZERO, _dash_direction * DASH_SPEED * DASH_SECONDS / scale.x, Color(1.0, 0.3, 0.3, 0.6), 3.0)
