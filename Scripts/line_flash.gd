extends Node2D

# A short-lived line along `points`, showing what an action just hit. Frees itself.

const LIFETIME := 0.25

var points: PackedVector2Array = []
var color := Color.WHITE
var width := 4.0
var _life := LIFETIME

func _process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		queue_free()
	queue_redraw()

func _draw() -> void:
	if points.size() >= 2:
		var strength := 0.6 if Settings.reduce_flashing else 1.0
		draw_polyline(points, Color(color, strength * maxf(_life, 0.0) / LIFETIME), width)
