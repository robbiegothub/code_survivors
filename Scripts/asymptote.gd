extends "res://Scripts/enemy.gd"

# Comes closer and closer to a ring around the player, ever more slowly, and never crosses
# it. It shoots from there instead. (Placeholder look.)

signal acted(what: String)  # shoot

const Look := preload("res://Scripts/look.gd")
const EnemyShot := preload("res://Scripts/enemy_shot.gd")
const RING := 235.0            # how close it wants to be
const CLOSING := 0.9           # share of what's left that it covers per second
const SHOT_SECONDS := 3.2
const SHOT_RANGE := 420.0

var _shoot_in := SHOT_SECONDS

func _physics_process(delta: float) -> void:
	super(delta)
	if _dead or _player == null or _sleep_time > 0.0:
		return
	_shoot_in -= delta
	if _shoot_in <= 0.0 and global_position.distance_to(_player.global_position) <= SHOT_RANGE:
		_shoot_in = SHOT_SECONDS
		var shot := EnemyShot.new()
		shot.position = global_position
		shot.from_boss = false
		shot.velocity = global_position.direction_to(_player.global_position) * EnemyShot.SPEED
		_player.get_parent().get_node("Projectiles").add_child(shot)
		acted.emit("shoot")
	queue_redraw()

func _wanted_velocity(direction: Vector2) -> Vector2:
	var left := global_position.distance_to(_player.global_position) - RING
	return direction * clampf(left * CLOSING, -speed, speed)

func _draw() -> void:
	var glow := clampf(1.0 - _shoot_in / 0.8, 0.0, 1.0)  # about to shoot
	draw_arc(Vector2.ZERO, 17.0, PI * 0.25, PI * 1.75, 24, Look.INK, 9.0)
	draw_arc(Vector2.ZERO, 17.0, PI * 0.25, PI * 1.75, 24, Look.THREAT, 5.0)
	draw_circle(Vector2.ZERO, 9.0, Look.INK)
	draw_circle(Vector2.ZERO, 6.5, Look.THREAT.lerp(Look.HOT, glow))
