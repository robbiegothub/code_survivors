extends Control

# The curve that enemies follow in the Calculus stage: a little of the past, now, and what's
# coming. The short line touching it is its slope, which says whether more or fewer are on
# the way. The filled area is how many just came. (Placeholder look.)

const Look := preload("res://Scripts/look.gd")
const PAST := 10.0             # seconds shown on either side of now
const AHEAD := 30.0
const SIZE := Vector2(260, 50)
const TANGENT_SECONDS := 4.0   # to each side
const STEEP := 0.006           # slopes under this share of the whole graph per second count as flat
const LAST := 300              # seconds; about how long a stage with a curve runs

var spawner: Node = null:      # set while there's a curve to show
	set(value):
		spawner = value
		if value != null and not visible:
			_top = range(LAST).map(value.rate_at).max()
		visible = value != null
		queue_redraw()

var _top := 1.0                # the highest the curve gets, so that the waves visibly grow

func _init() -> void:
	custom_minimum_size = SIZE
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false

# How fast the number of enemies is changing: above 0 means more are on the way.
func slope() -> float:
	var now: float = spawner.stage_time
	return (spawner.rate_at(now + 0.5) - spawner.rate_at(now - 0.5)) / _top

# Shown next to the stage's goal.
func slope_text() -> String:
	return "steady" if absf(slope()) < STEEP else "more coming" if slope() > 0.0 else "calming down"

func _spot(seconds: float) -> Vector2:
	var at: float = spawner.stage_time + seconds
	var height: float = spawner.rate_at(maxf(at, 0.0)) / _top
	return Vector2((seconds + PAST) / (PAST + AHEAD) * size.x, (size.y - 4.0) - height * (size.y - 10.0))

func _draw() -> void:
	if spawner == null:
		return
	draw_style_box(Look.panel(Color(Look.INK, 0.85), Look.EDGE, 2, 8), Rect2(Vector2.ZERO, size))
	var curve: PackedVector2Array = []
	var past: PackedVector2Array = []
	for i in 41:
		var seconds := lerpf(-PAST, AHEAD, i / 40.0)
		curve.append(_spot(seconds))
		if seconds <= 0.0:
			past.append(_spot(seconds))
	var now := _spot(0.0)
	for i in past.size() - 1:
		draw_colored_polygon([past[i], past[i + 1], Vector2(past[i + 1].x, size.y - 2.0), Vector2(past[i].x, size.y - 2.0)], Color(Look.THREAT, 0.45))
	draw_polyline(curve, Look.DIM, 2.0, true)
	draw_line(Vector2(now.x, 3.0), Vector2(now.x, size.y - 3.0), Color(Look.BONE, 0.4), 1.0)
	var step := _spot(0.5) - _spot(-0.5)
	draw_line(now - step * TANGENT_SECONDS, now + step * TANGENT_SECONDS, Look.HOT, 3.0, true)
	draw_circle(now, 4.0, Look.BONE)
