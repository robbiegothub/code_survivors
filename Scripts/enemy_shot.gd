extends Node2D

# A shot fired at the player. Simple enough to not need physics.

const Look := preload("res://Scripts/look.gd")
const ART := preload("res://Assets/art/enemy_shot.svg")
const SPEED := 170.0
const HIT_DISTANCE := 34.0
const DAMAGE := 10

var velocity := Vector2.ZERO
var from_boss := true
var _life := 4.0

@onready var _player: Node2D = get_tree().get_first_node_in_group("player")

func _ready() -> void:
	add_to_group("enemy_shots")

func _physics_process(delta: float) -> void:
	position += velocity * delta
	if not Settings.reduce_motion:
		rotation += 4.0 * delta
	_life -= delta
	if global_position.distance_to(_player.global_position) <= HIT_DISTANCE:
		_player.take_damage(DAMAGE)
		queue_free()
	elif _life <= 0.0:
		queue_free()

func _draw() -> void:
	Look.draw_art(self, ART)
