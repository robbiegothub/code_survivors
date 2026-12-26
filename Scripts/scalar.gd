extends "res://Scripts/enemy.gd"

# Makes the enemies around it twice as tough, the way multiplying by 2 scales a vector.
# Worth taking out first.

signal acted(what: String)  # double

const SCALE_SECONDS := 3.0
const SCALE_RANGE := 170.0
const TARGETS := 2

var _scale_in := SCALE_SECONDS

func _physics_process(delta: float) -> void:
	super(delta)
	if _dead or _sleep_time > 0.0:
		return
	_scale_in -= delta
	if _scale_in <= 0.0:
		_scale_in = SCALE_SECONDS
		_scale_others()
	queue_redraw()

func _scale_others() -> void:
	var left := TARGETS
	for other in get_tree().get_nodes_in_group("enemies"):
		if left == 0:
			break
		if other != self and other.global_position.distance_to(global_position) <= SCALE_RANGE and other.double_up():
			left -= 1
	if left < TARGETS:
		acted.emit("double")

func _draw() -> void:
	# The ring reaches out as the next scaling gets close.
	draw_arc(Vector2.ZERO, lerpf(SCALE_RANGE, 18.0, _scale_in / SCALE_SECONDS), 0.0, TAU, 48, Color(1.0, 0.9, 0.5, 0.35), 2.0)
	draw_circle(Vector2.ZERO, 18.0, Color(0.25, 0.18, 0.02))
	draw_circle(Vector2.ZERO, 15.0, Color(1.0, 0.88, 0.45))
	draw_string(ThemeDB.fallback_font, Vector2(-14, 6), "x2", HORIZONTAL_ALIGNMENT_CENTER, 28, 16, Color(0.25, 0.18, 0.02))
