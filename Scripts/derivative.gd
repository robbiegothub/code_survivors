extends "res://Scripts/enemy.gd"

# Looks at how fast the player is moving, which is the derivative of where they are, to work
# out where they'll be, and cuts them off there. Changing direction throws it off.
# (Placeholder look.)

signal acted(what: String)  # aim

const Look := preload("res://Scripts/look.gd")
const AIM_SECONDS := 1.3
const MAX_LEAD := 1.6      # seconds ahead it dares to guess
const ARRIVED := 24.0

var spot := Vector2.ZERO   # where it's heading
var _aim_in := 0.0

func _physics_process(delta: float) -> void:
	if _player != null and _sleep_time <= 0.0:
		_aim_in -= delta
		if _aim_in <= 0.0:
			_aim()
	super(delta)
	queue_redraw()

func _aim() -> void:
	_aim_in = AIM_SECONDS
	var lead := minf(global_position.distance_to(_player.global_position) / speed, MAX_LEAD)
	spot = _player.global_position + _player.velocity * lead
	acted.emit("aim")

func _wanted_velocity(direction: Vector2) -> Vector2:
	if global_position.distance_to(spot) < ARRIVED:
		return direction * speed
	return global_position.direction_to(spot) * speed

func _draw() -> void:
	var to := to_local(spot)
	if to.length() > ARRIVED * 2.0:
		draw_dashed_line(to.normalized() * 22.0, to, Color(Look.HOT, 0.5), 2.0, 8.0)
		draw_arc(to, 9.0, 0.0, TAU, 20, Look.HOT, 2.0)
	var way := to.normalized() if to.length() > 1.0 else Vector2.RIGHT
	var side := way.orthogonal() * 13.0
	draw_colored_polygon([way * 22.0, side - way * 14.0, -way * 5.0, -side - way * 14.0], Look.INK)
	draw_colored_polygon([way * 17.0, side * 0.7 - way * 10.0, -way * 3.0, -side * 0.7 - way * 10.0], Look.THREAT)
