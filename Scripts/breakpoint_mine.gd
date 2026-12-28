extends Node2D

# Dropped by the Breakpoint action: waits, then explodes when an enemy reaches it.

const Look := preload("res://Scripts/look.gd")
const ART := preload("res://Assets/art/breakpoint.svg")

# Wide enough to catch an enemy that's touching a player standing on the mine.
const TRIGGER_RADIUS := 65.0
const BLAST_RADIUS := 90.0

var weapon: WeaponController
var damage := 1
var color: Color

func _physics_process(_delta: float) -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if global_position.distance_to(e.global_position) <= TRIGGER_RADIUS + e.extra_reach:
			set_physics_process(false)
			queue_free()
			weapon.explode(global_position, BLAST_RADIUS, damage, color)
			return

func _draw() -> void:
	Look.draw_art(self, ART)
