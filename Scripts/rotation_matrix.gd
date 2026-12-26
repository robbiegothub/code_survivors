extends "res://Scripts/enemy.gd"

# Four enemies in a square that spins as it closes in. One rotation moves all four corners
# at once, the way a matrix moves every point of a shape.

const Look := preload("res://Scripts/look.gd")
const SPIN := 1.6             # radians per second
const NEAR_RADIUS := 34.0     # the square tightens as it reaches the player
const FAR_RADIUS := 90.0
const LOST := 260.0           # this far from its corner: it was brought back to the edge

# What the four share.
class Square extends RefCounted:
	var members: Array = []
	var center := Vector2.ZERO
	var angle := 0.0
	var radius := FAR_RADIUS

var square: Square
var corner := 0

func _ready() -> void:
	super()
	if square == null:
		_form_square()

func _form_square() -> void:
	square = Square.new()
	square.center = global_position
	square.members = [self]
	for i in range(1, 4):
		var copy: Node2D = load(scene_file_path).instantiate()
		copy.square = square
		copy.corner = i
		copy.max_health = max_health
		copy.speed = speed
		copy.position = position
		square.members.append(copy)
		get_parent().add_child.call_deferred(copy)

func _physics_process(delta: float) -> void:
	if _player != null and not _dead:
		if _leads():
			square.center = square.center.move_toward(_player.global_position, speed * delta)
			square.radius = clampf(square.center.distance_to(_player.global_position) * 0.4, NEAR_RADIUS, FAR_RADIUS)
			square.angle += SPIN * delta
		if global_position.distance_to(corner_position()) > LOST:
			square.center = global_position
			for member in square.members:
				if is_instance_valid(member) and member.is_inside_tree():
					member.global_position = member.corner_position()
	super(delta)
	queue_redraw()

func corner_position() -> Vector2:
	return square.center + Vector2.from_angle(square.angle + corner * PI / 2.0) * square.radius

# The first one that's able to moves the square along.
func _leads() -> bool:
	for member in square.members:
		if is_instance_valid(member) and not member._dead and member._sleep_time <= 0.0:
			return member == self
	return false

func _wanted_velocity(_direction: Vector2) -> Vector2:
	return ((corner_position() - global_position) * 10.0).limit_length(speed * 3.0)

# Each one is a corner of the same frame, so all four turn together.
func _draw() -> void:
	$Sprite2D.rotation = square.angle + corner * PI / 2.0
	var next: Variant = square.members[(corner + 1) % 4] if square.members.size() == 4 else null
	if is_instance_valid(next) and next.is_inside_tree() and not next._dead:
		var to := to_local(next.global_position)
		if to.length() < LOST:
			draw_dashed_line(to.normalized() * 20.0, to - to.normalized() * 20.0, Color(Look.THREAT, 0.7), 3.0, 7.0)
