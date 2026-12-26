extends "res://Scripts/enemy.gd"

# The way out of an Infinite Loop. Any attack can hit it. It isn't a real enemy: it does no
# damage, gives no reward, and the player can walk through it.

const Look := preload("res://Scripts/look.gd")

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
	var pulse := 0.5 if Settings.reduce_flashing or Settings.reduce_motion else 0.5 + 0.5 * sin(Time.get_ticks_msec() / 120.0)
	draw_circle(Vector2.ZERO, 30.0 + 5.0 * pulse, Color(Look.MINT, 0.25))
	draw_arc(Vector2.ZERO, 30.0 + 5.0 * pulse, 0.0, TAU, 40, Look.MINT, 2.5, true)
