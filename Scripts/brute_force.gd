extends "res://Scripts/enemy.gd"

# Slow, huge and hard to stop.

const Look := preload("res://Scripts/look.gd")
const TRIES_PER_SECOND := 9.0

var _tried := randf() * 512.0

func _ready() -> void:
	super()
	extra_reach = 15.0 * (scale.x - 1.0)

func _process(delta: float) -> void:
	if _sleep_time <= 0.0:
		_tried += delta * (1.0 if Settings.reduce_flashing else TRIES_PER_SECOND)
		queue_redraw()

# Its dials count through every combination, one after another. (Drawn at its own scale.)
func _draw() -> void:
	for i in 9:
		if int(_tried) >> i & 1:
			var at := Vector2(-22.5 + (i % 3) * 16.0, -28.4 + (i / 3) * 9.6) / scale.x
			draw_rect(Rect2(at + Vector2(1.6, 1.4) / scale.x, Vector2(9.8, 4.0) / scale.x), Look.HOT)
