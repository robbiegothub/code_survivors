extends "res://Scripts/enemy.gd"

# Splits into two smaller copies when it dies, and those split once more.

const HALF := preload("res://Assets/art/fork_bomb_half.svg")

var copies_left := 2

func _ready() -> void:
	super()
	if copies_left < 2:
		$Sprite2D.texture = HALF
		$Sprite2D.scale *= 1.5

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
