extends "res://Scripts/enemy.gd"

# Slow and tough. Blocks shots that hit its front, but turns slowly, so the player can get
# around it. Attacks that aren't shots go straight through.

const TURN_SPEED := 1.2                 # radians per second
const COVER := deg_to_rad(65.0)         # how far to each side of the front is protected
const BLOCK_FLASH := 0.15

var facing := Vector2.RIGHT
var _flash := 0.0

func _ready() -> void:
	super()
	facing = global_position.direction_to(_player.global_position)

func _physics_process(delta: float) -> void:
	super(delta)
	_flash = maxf(_flash - delta, 0.0)
	if _sleep_time <= 0.0:
		var turn := facing.angle_to(_player.global_position - global_position)
		facing = facing.rotated(clampf(turn, -TURN_SPEED * delta, TURN_SPEED * delta))
	queue_redraw()

func blocks_shot(direction: Vector2) -> bool:
	if absf(facing.angle_to(-direction)) > COVER:
		return false
	_flash = BLOCK_FLASH
	return true

func _draw() -> void:
	draw_circle(Vector2.ZERO, 17.0, Color(0.2, 0.08, 0.05))
	draw_circle(Vector2.ZERO, 14.0, Color(0.6, 0.25, 0.2))
	var wall := Color(1.0, 0.45, 0.25)
	if _flash > 0.0:
		wall = wall.lightened(0.3) if Settings.reduce_flashing else Color.WHITE
	draw_arc(Vector2.ZERO, 25.0, facing.angle() - COVER, facing.angle() + COVER, 16, Color(0.2, 0.08, 0.05), 11.0)
	# Bricks, with gaps between them.
	for i in 5:
		var from := facing.angle() - COVER + i * COVER * 2.0 / 5.0 + 0.04
		draw_arc(Vector2.ZERO, 25.0, from, from + COVER * 2.0 / 5.0 - 0.08, 6, wall, 7.0)
