extends "res://Scripts/enemy.gd"

# Slow, huge and hard to stop.

func _ready() -> void:
	super()
	extra_reach = 15.0 * (scale.x - 1.0)

func _draw() -> void:
	draw_rect(Rect2(-17, -17, 34, 34), Color(0.12, 0.12, 0.16))
	draw_rect(Rect2(-14, -14, 28, 28), Color(0.55, 0.58, 0.68))
	# Every combination, one after another.
	for x in 3:
		for y in 3:
			draw_rect(Rect2(-10 + x * 8, -10 + y * 8, 4, 4), Color(0.12, 0.12, 0.16))
