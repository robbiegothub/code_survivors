extends "res://Scripts/enemy.gd"

# Slow and tough. Blocks shots that hit its front, but turns slowly, so the player can get
# around it. Attacks that aren't shots go straight through.

const Look := preload("res://Scripts/look.gd")
const TURN_SPEED := 1.2                 # radians per second
const COVER := deg_to_rad(65.0)         # how far to each side of the front is protected
const BLOCK_FLASH := 0.15
const PLATES := 5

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

# Plates that show which side is protected.
func _draw() -> void:
	var plate := COVER * 2.0 / PLATES
	var inner := Color("c2566e")
	var outer := Color("ff9b4d")
	if _flash > 0.0:
		inner = inner.lightened(0.3) if Settings.reduce_flashing else Color.WHITE
		outer = outer.lightened(0.3) if Settings.reduce_flashing else Color.WHITE
	for i in PLATES:
		var from := facing.angle() - COVER + i * plate
		draw_arc(Vector2.ZERO, 41.0, from + 0.02, from + plate - 0.02, 8, Look.INK, 11.0)
		draw_arc(Vector2.ZERO, 41.0, from + 0.05, from + plate - 0.05, 8, inner, 7.5)
		draw_arc(Vector2.ZERO, 43.5, from + 0.07, from + plate - 0.07, 8, outer, 2.5)
