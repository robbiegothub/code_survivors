extends Node2D

# One term of the Divergence's series. It drifts away from the boss, and the player catches
# it by running over it. (Placeholder look.)

signal caught

const Look := preload("res://Scripts/look.gd")
const CATCH_DISTANCE := 48.0
const RUNNING_OUT := 1.6   # seconds before the end that it starts to blink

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
	var color := Look.MINT
	if life < RUNNING_OUT and not Settings.reduce_flashing and fposmod(life, 0.4) < 0.2:
		color = Look.HOT
	draw_circle(Vector2.ZERO, 18.0, Color(Look.INK, 0.9))
	draw_arc(Vector2.ZERO, 15.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(life / _full_life, 0.0, 1.0), 32, color, 3.5)
	draw_line(Vector2(-6, 0), Vector2(6, 0), color, 3.0)
	draw_line(Vector2(0, -6), Vector2(0, 6), color, 3.0)
