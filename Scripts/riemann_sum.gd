extends "res://Scripts/enemy.gd"

# Adds up every moment it's alive: a new bar each time, the way thin bars add up to the area
# under a curve. The longer it's left, the bigger and tougher it is, and the more it's worth.
# (Placeholder look.)

signal acted(what: String)  # grow

const Look := preload("res://Scripts/look.gd")
const GROW_SECONDS := 1.6
const MAX_BARS := 9
const GROWTH := 1.07       # in size, for each bar

var bars := 1
var _grow_in := GROW_SECONDS
var _first_health: int

func _ready() -> void:
	super()
	_first_health = max_health

func _physics_process(delta: float) -> void:
	super(delta)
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
	draw_rect(Rect2(-18, -18, 36, 36), Look.INK)
	draw_rect(Rect2(-18, -18, 36, 36), Look.THREAT, false, 2.0)
	for i in bars:
		var height := 6.0 + 24.0 * sin(PI * (i + 1.0) / (MAX_BARS + 1.0))
		draw_rect(Rect2(-15.5 + i * 3.5, 15.0 - height, 2.8, height), Look.THREAT)
