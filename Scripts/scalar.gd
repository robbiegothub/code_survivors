extends "res://Scripts/enemy.gd"

# Makes the enemies around it twice as tough, the way multiplying by 2 scales a vector.
# Worth taking out first.

signal acted(what: String)  # double

const Look := preload("res://Scripts/look.gd")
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

# A dashed ring reaches out as the next doubling gets close.
func _draw() -> void:
	var near := 1.0 - _scale_in / SCALE_SECONDS
	var reach := lerpf(24.0, SCALE_RANGE, near)
	var dashes := 24
	for i in dashes:
		var from := TAU * i / dashes
		draw_arc(Vector2.ZERO, reach, from, from + TAU / dashes * 0.6, 4, Color(Look.HOT, 0.25 + 0.5 * near), 2.5)
