extends Node2D

# A scan ring shown for a moment where an area was hit, purely for feedback. Spawned by
# WeaponController and frees itself.

const LIFETIME := 0.3

var radius: float = 50.0
var color := Color.WHITE
var _life := LIFETIME

func _process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var t := _life / LIFETIME          # 1 -> 0 over the flash's life
	if Settings.reduce_flashing:
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 64, Color(color, 0.6 * t), 2.0, true)
		return
	draw_circle(Vector2.ZERO, radius, Color(color, 0.18 * t))
	draw_arc(Vector2.ZERO, radius - 6.0, 0.0, TAU, 64, Color(color, 0.3 * t), 6.0)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 64, Color(color, t), 2.0, true)
	for i in 4:
		var from := TAU * i / 4.0 + 0.6 + (1.0 - t) * 0.5
		draw_arc(Vector2.ZERO, radius + 6.0, from, from + 0.37, 16, Color(color, t), 3.0, true)
