extends "res://Scripts/enemy.gd"

# Halves its distance to the player with every jump, the way binary search halves what's
# left to look through. It marks where it will land first, so the player can move.

signal acted(what: String)  # mark or jump

const JUMP_SECONDS := 1.6
const WARN_SECONDS := 0.5
const TOO_CLOSE := 70.0     # near enough to just walk

var _jump_in := JUMP_SECONDS
var _landing: Variant = null

func _physics_process(delta: float) -> void:
	super(delta)
	if _dead or _sleep_time > 0.0:
		return
	_jump_in -= delta
	if _landing == null and _jump_in <= WARN_SECONDS and global_position.distance_to(_player.global_position) > TOO_CLOSE:
		_landing = global_position.lerp(_player.global_position, 0.5)
		acted.emit("mark")
	if _jump_in <= 0.0:
		_jump_in = JUMP_SECONDS
		if _landing != null:
			global_position = _landing
			_landing = null
			acted.emit("jump")
	queue_redraw()

func _draw() -> void:
	if _landing != null:
		var spot := to_local(_landing)
		draw_line(Vector2.ZERO, spot, Color(1.0, 0.85, 0.3, 0.35), 2.0)
		draw_arc(spot, 12.0, 0.0, TAU, 20, Color(1.0, 0.85, 0.3, 0.8), 2.0)
	# A square split in two, one half ruled out.
	draw_rect(Rect2(-16, -16, 32, 32), Color(0.2, 0.15, 0.02))
	draw_rect(Rect2(-13, -13, 13, 26), Color(1.0, 0.85, 0.3))
	draw_rect(Rect2(1, -13, 12, 26), Color(0.5, 0.42, 0.2))
