extends Node2D

# A short-lived expanding ring drawn where a Damage Area block fired, purely for
# feedback. Spawned by WeaponController.op_damage_area and frees itself.

var radius: float = 50.0
var color := Color(1.0, 0.6, 0.15)
var _life: float = 0.25
var _max_life: float = 0.25

func _process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var t := _life / _max_life          # 1 -> 0 over the flash's life
	var fill := Color(color, 0.25 * t)
	var ring := Color(color.lightened(0.2), (0.6 if Settings.reduce_flashing else 0.8) * t)
	if not Settings.reduce_flashing:
		draw_circle(Vector2.ZERO, radius, fill)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, ring, 2.0)
