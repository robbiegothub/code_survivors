extends "res://Scripts/enemy.gd"

# Adds up every moment it's alive: a new bar each time, the way thin bars add up to the area
# under a curve. The longer it's left, the bigger and tougher it is, and the more it's worth.

signal acted(what: String)  # grow

const Art := preload("res://Scripts/calculus_art.gd")
const GROW_SECONDS := 1.6
const MAX_BARS := 9
const GROWTH := 1.07       # in size, for each bar

var bars := 1
var _grow_in := GROW_SECONDS
var _first_health: int
var _was_flinching := false

func _ready() -> void:
	super()
	_first_health = max_health

func _physics_process(delta: float) -> void:
	super(delta)
	if _flinch > 0.0 or _was_flinching:
		queue_redraw()
	_was_flinching = _flinch > 0.0
	if _dead or _sleep_time > 0.0 or bars >= MAX_BARS:
		return
	_grow_in -= delta
	if _grow_in <= 0.0:
		_grow_in = GROW_SECONDS
		_grow()

func _grow() -> void:
	bars += 1
	max_health += _first_health / 2
	current_health += _first_health / 2
	xp_value += 2
	scale *= GROWTH
	extra_reach = 15.0 * (scale.x - 1.0)
	acted.emit("grow")
	queue_redraw()

func _draw() -> void:
	var amount := (bars - 1.0) / (MAX_BARS - 1.0)
	draw_set_transform(Vector2(0, 5.0 * amount) + flinch_offset(), 0.0, flinch_squash() / scale)  # the drawing has its own sizes
	Art.draw_riemann_sum(self, amount)
