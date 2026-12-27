extends Node2D

# One term of the Divergence's series. It drifts away from the boss, and the player catches
# it by running over it.

signal caught

const Art := preload("res://Scripts/calculus_art.gd")
const CATCH_DISTANCE := 48.0

var target := Vector2.ZERO # where it drifts to
var life := 1.0            # seconds until it's added up
var _full_life := 1.0

@onready var _player: Node2D = get_tree().get_first_node_in_group("player")

func _ready() -> void:
	z_index = 1            # over the crowd
	_full_life = life

func _physics_process(delta: float) -> void:
	life -= delta
	position = position.lerp(target, minf(2.2 * delta, 1.0))
	if not is_queued_for_deletion() and global_position.distance_to(_player.global_position) <= CATCH_DISTANCE:
		caught.emit()
		queue_free()
	queue_redraw()

func _draw() -> void:
	Art.draw_term(self, clampf(life / _full_life, 0.0, 1.0))
