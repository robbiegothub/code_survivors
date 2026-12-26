extends Node2D

# The belt that runs round the Infinite Loop. Plates light up one by one through each loop;
# when the light gets all the way round, the boss heals. The exit takes the place of one plate.

const Look := preload("res://Scripts/look.gd")
const PLATE := preload("res://Assets/art/belt_plate.svg")
const PLATE_LIT := preload("res://Assets/art/belt_plate_lit.svg")
const PLATE_BROKEN := preload("res://Assets/art/belt_plate_broken.svg")
const PLATES := 22

var _angle := 0.0

@onready var _boss: Node2D = get_parent()

func _ready() -> void:
	scale = Vector2.ONE / _boss.scale  # work in ordinary pixels

func _process(delta: float) -> void:
	if _boss._exit != null:
		_angle = _boss._exit_angle
	elif _boss.broken_left <= 0.0:
		_angle += _boss.EXIT_TURN_SPEED * delta
	queue_redraw()

func _draw() -> void:
	var broken: bool = _boss.broken_left > 0.0
	draw_arc(Vector2.ZERO, _boss.EXIT_DISTANCE, 0.0, TAU, 64, Color(Look.INK, 0.55), 40.0)
	if _boss._dash_time > _boss.DASH_SECONDS:
		_draw_dash_warning()
	var lit := int(PLATES * _boss._loop_time / _boss.LOOP_SECONDS)
	for i in PLATES:
		if i == 0 and _boss._exit != null:
			continue
		var angle := _angle + TAU * i / PLATES
		var out: float = _boss.EXIT_DISTANCE
		var plate := PLATE_LIT if i <= lit else PLATE
		if broken:
			plate = PLATE_BROKEN
			out += (i * 7 % 5) * 2.5  # knocked out of line
		Look.draw_art(self, plate, Vector2.from_angle(angle) * out, angle)

# Where it's about to charge.
func _draw_dash_warning() -> void:
	var along: Vector2 = _boss._dash_direction
	var side := along.orthogonal() * 34.0
	var length: float = _boss.DASH_SPEED * _boss.DASH_SECONDS + 50.0
	draw_colored_polygon([side, side + along * length, -side + along * length, -side], Color(Look.THREAT, 0.35))
	for i in range(3, int(length / 45.0) + 1):
		var tip := along * i * 45.0
		draw_polyline([tip - along * 22.0 + side * 0.7, tip, tip - along * 22.0 - side * 0.7], Look.HOT, 5.0)
