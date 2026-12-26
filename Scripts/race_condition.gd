extends "res://Scripts/enemy.gd"

# Fast and fragile. The spawner sends two at once, from opposite sides.

func _physics_process(delta: float) -> void:
	super(delta)
	queue_redraw()

func _draw() -> void:
	# An arrowhead pointing where it's going.
	var forward := velocity.normalized() if velocity.length() > 1.0 else Vector2.RIGHT
	var side := forward.orthogonal()
	draw_colored_polygon([forward * 21.0, side * 14.0 - forward * 13.0, side * -14.0 - forward * 13.0], Color(0.05, 0.15, 0.2))
	draw_colored_polygon([forward * 15.0, side * 9.0 - forward * 9.0, side * -9.0 - forward * 9.0], Color(0.3, 0.9, 1.0))
