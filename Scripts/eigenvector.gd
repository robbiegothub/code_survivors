extends "res://Scripts/enemy.gd"

# Never turns: it aims once, then only gets faster along that line. A transformation can
# stretch an eigenvector, but can't change the line it's on.

signal acted(what: String)  # charge

const STRETCH_PER_SECOND := 0.7
const MAX_STRETCH := 4.0
const MAX_SPEED := 420.0
const JUMP := 80.0            # moved this far in one step: it was brought back to the edge

var heading := Vector2.ZERO
var stretch := 1.0
var _last_position := Vector2.ZERO

func _physics_process(delta: float) -> void:
	if _player != null and (heading == Vector2.ZERO or global_position.distance_to(_last_position) > JUMP):
		heading = global_position.direction_to(_player.global_position)
		stretch = 1.0
		acted.emit("charge")
	super(delta)
	_last_position = global_position
	if _sleep_time <= 0.0:
		stretch = minf(stretch + STRETCH_PER_SECOND * delta, MAX_STRETCH)
	queue_redraw()

func _wanted_velocity(_direction: Vector2) -> Vector2:
	return heading * minf(speed * stretch, MAX_SPEED)

# It can only be moved along its own line.
func push_by(offset: Vector2) -> void:
	super(offset.dot(heading) * heading)

func _draw() -> void:
	var side := heading.orthogonal()
	var length := 12.0 + 7.0 * stretch
	draw_line(heading * length, heading * 400.0, Color(1.0, 0.5, 0.75, 0.25), 2.0)
	draw_line(heading * -length, heading * (length - 8.0), Color(0.25, 0.05, 0.15), 11.0)
	draw_line(heading * -(length - 2.0), heading * (length - 8.0), Color(1.0, 0.5, 0.75), 6.0)
	draw_colored_polygon([heading * (length + 6.0), heading * (length - 9.0) + side * 14.0, heading * (length - 9.0) - side * 14.0], Color(1.0, 0.5, 0.75))
