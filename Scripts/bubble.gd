extends "res://Scripts/enemy.gd"

# Bubble sort, on legs: every so often it swaps places with an enemy that's nearer the
# player, until it's at the front.

signal acted(what: String)  # swap

const Look := preload("res://Scripts/look.gd")
const HOLDER := preload("res://Assets/art/bubble_holder.svg")
const SWAP_SECONDS := 2.0
const SWAP_RANGE := 170.0
const MIN_GAIN := 25.0      # not worth swapping for less

var _swap_in := SWAP_SECONDS

func _physics_process(delta: float) -> void:
	super(delta)
	if _dead or _sleep_time > 0.0:
		return
	_swap_in -= delta
	if _swap_in <= 0.0:
		_swap_in = SWAP_SECONDS
		_swap_forward()
	queue_redraw()

func _swap_forward() -> void:
	var here := global_position.distance_to(_player.global_position)
	var best: Node2D = null
	var best_distance := here - MIN_GAIN
	for other in get_tree().get_nodes_in_group("enemies"):
		if other == self or other.is_boss or other.global_position.distance_to(global_position) > SWAP_RANGE:
			continue
		var distance: float = other.global_position.distance_to(_player.global_position)
		if distance < best_distance:
			best = other
			best_distance = distance
	if best != null:
		var place := global_position
		global_position = best.global_position
		best.global_position = place
		acted.emit("swap")

# The holder swells and warms up as the next swap gets close.
func _draw() -> void:
	var near := 1.0 - _swap_in / SWAP_SECONDS
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * Look.ART_SCALE * (0.95 + 0.4 * near * near))
	draw_texture(HOLDER, -HOLDER.get_size() / 2.0, Color.WHITE.lerp(Color(1.35, 1.25, 1.0), near))
