extends "res://Scripts/enemy.gd"

# The way out of an Infinite Loop. Any attack can hit it. It isn't a real enemy: it does no
# damage, gives no reward, and the player can walk through it.

func _init() -> void:
	is_boss = true  # can't be frozen, pushed around or pruned

func _physics_process(delta: float) -> void:
	_process_effects(delta)  # the boss moves it
	queue_redraw()

func die() -> void:
	_dead = true
	remove_from_group("enemies")
	queue_free()
	died.emit()

func _draw() -> void:
	var pulse := 1.0 if Settings.reduce_flashing else 1.0 + 0.12 * sin(Time.get_ticks_msec() / 120.0)
	draw_circle(Vector2.ZERO, 24.0 * pulse, Color(0.3, 1.0, 0.5, 0.3))
	# A doorway.
	draw_rect(Rect2(-13, -17, 26, 34), Color(0.03, 0.2, 0.08))
	draw_rect(Rect2(-9, -13, 18, 30), Color(0.4, 1.0, 0.55))
	draw_circle(Vector2(4, 3), 2.5, Color(0.03, 0.2, 0.08))
