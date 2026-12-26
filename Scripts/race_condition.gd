extends "res://Scripts/enemy.gd"

# Fast and fragile. The spawner sends two at once, from opposite sides.

func _physics_process(delta: float) -> void:
	super(delta)
	if velocity.length() > 1.0:
		$Sprite2D.rotation = velocity.angle()  # points where it's going
