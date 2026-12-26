extends "res://Scripts/enemy.gd"

# Never turns: it aims once, then only gets faster along that line. A transformation can
# stretch an eigenvector, but can't change the line it's on.

signal acted(what: String)  # charge

const Look := preload("res://Scripts/look.gd")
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

# A shaft that stretches with its speed, and a dashed line to where it's heading.
func _draw() -> void:
	$Sprite2D.rotation = heading.angle()
	draw_set_transform(Vector2.ZERO, heading.angle())
	for i in range(3, 3 + int(6.0 * stretch)):
		draw_line(Vector2(i * 16.0, 0), Vector2(i * 16.0 + 9.0, 0), Color(Look.HOT, 0.6), 2.5)
	var length := 14.0 + 13.0 * stretch
	draw_rect(Rect2(-length - 2.0, -6.5, length, 13.0), Look.INK)
	draw_rect(Rect2(-length, -4.5, length, 9.0), Look.THREAT)
	draw_rect(Rect2(-length, 1.5, length, 3.0), Color("93264f"))
	for i in int((length - 10.0) / 10.0):
		draw_rect(Rect2(-18.0 - i * 10.0, -4.5, 3.0, 9.0), Color("ff8c9a"))
