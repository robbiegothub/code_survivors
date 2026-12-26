extends "res://Scripts/enemy.gd"

# Splits into two smaller copies when it dies, and those split once more.

var copies_left := 2

func die() -> void:
	super()
	if copies_left <= 0:
		return
	for side in [-1.0, 1.0]:
		var copy: Node2D = load(scene_file_path).instantiate()
		copy.copies_left = copies_left - 1
		copy.max_health = maxi(max_health / 2, 1)
		copy.speed = speed * 1.15
		copy.xp_value = maxi(xp_value / 2, 1)
		copy.scale = scale * 0.75
		copy.position = position + Vector2(side * 18.0, randf_range(-10.0, 10.0))
		get_parent().add_child.call_deferred(copy)  # a shot may have killed us mid-physics

func _draw() -> void:
	draw_circle(Vector2.ZERO, 18.0, Color(0.2, 0.1, 0.05))
	draw_circle(Vector2.ZERO, 15.0, Color(1.0, 0.6, 0.2))
	# A fork: one line in, two out.
	var ink := Color(0.2, 0.1, 0.05)
	draw_line(Vector2(0, 9), Vector2.ZERO, ink, 3.0)
	draw_line(Vector2.ZERO, Vector2(-7, -8), ink, 3.0)
	draw_line(Vector2.ZERO, Vector2(7, -8), ink, 3.0)
