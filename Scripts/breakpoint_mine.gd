extends Node2D

# Dropped by the Breakpoint action: waits, then explodes when an enemy reaches it.

# Wide enough to catch an enemy that's touching a player standing on the mine.
const TRIGGER_RADIUS := 65.0
const BLAST_RADIUS := 90.0

var weapon: WeaponController
var damage := 1

func _physics_process(_delta: float) -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if global_position.distance_to(e.global_position) <= TRIGGER_RADIUS + e.extra_reach:
			set_physics_process(false)
			queue_free()
			weapon.explode(global_position, BLAST_RADIUS, damage)
			return

func _draw() -> void:
	draw_circle(Vector2.ZERO, 11.0, Color(0.35, 0.05, 0.05))
	draw_circle(Vector2.ZERO, 8.0, Color(0.95, 0.25, 0.25))
