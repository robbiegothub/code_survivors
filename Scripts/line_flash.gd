extends Node2D

# A short-lived line along `points`, showing what an action just hit. Frees itself.

const Look := preload("res://Scripts/look.gd")
const LIFETIME := 0.3
const GAP := 25.0    # stops short of whoever it points at, so they stay visible

var points: PackedVector2Array = []
var color := Color.WHITE
var width := 2.5
var traced := true   # bends at 45 degrees like a trace on the board, with an arrow at each point
var strip := false    # fills its width and nothing more, in its own color: an attack that hits a whole strip
var _life := LIFETIME

func _process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		queue_free()
	queue_redraw()

func _draw() -> void:
	var t := maxf(_life, 0.0) / LIFETIME * (0.6 if Settings.reduce_flashing else 1.0)
	if strip:
		draw_polyline(points, Color(color, 0.75 * t), width)
		return
	if not traced:
		_draw_glowing(points, t)
		return
	for i in points.size() - 1:
		var route := _trace(points[i], points[i + 1])
		if route.size() < 2:
			continue
		_draw_glowing(route, t)
		var along := route[-2].direction_to(route[-1])
		var tip := route[-1] + along * 6.0
		var side := along.orthogonal() * 6.0
		draw_colored_polygon([tip, tip - along * 12.0 + side, tip - along * 12.0 - side], Color(Look.MINT_LIGHT, t))

func _draw_glowing(route: PackedVector2Array, t: float) -> void:
	if not Settings.reduce_flashing:
		draw_polyline(route, Color(color, 0.35 * t), width * 3.5)
	draw_polyline(route, Color(Look.MINT_LIGHT, t), width, true)

# Straight, then diagonal. Empty if the two points are too close to draw anything between.
func _trace(from: Vector2, to: Vector2) -> PackedVector2Array:
	if from.distance_to(to) < GAP * 2.5:
		return []
	var gap := to - from
	var bend := to - gap.sign() * minf(absf(gap.x), absf(gap.y))
	var route: PackedVector2Array = [from]
	if bend.distance_to(from) > GAP + 5.0 and bend.distance_to(to) > GAP + 5.0:
		route.append(bend)
	route.append(to)
	route[0] = from.move_toward(route[1], GAP)
	route[-1] = to.move_toward(route[-2], GAP)
	return route
