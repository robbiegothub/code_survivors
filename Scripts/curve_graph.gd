extends Control

# The curve that enemies follow in the Calculus stage: a little of the past, now, and what's
# coming. The arrow touching it is its slope, which says whether more or fewer are on the
# way, and so does the sign on the left. The area under it is how many come.

const Look := preload("res://Scripts/look.gd")
const Art := preload("res://Scripts/calculus_art.gd")
const PAST := 6.0              # seconds shown on either side of now
const AHEAD := 30.0
const SIZE := Vector2(224, 52)
const STEADY := 0.006          # slopes under this share of the whole graph per second count as flat
const STEEP := 0.03            # and over this one they're steep
const PLOT := Rect2(42, 9, 174, 36)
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

# Up for more enemies, down for fewer: 2 steeply, 1 a little, 0 steady.
func arrows() -> int:
	var now := slope()
	return 0 if absf(now) < STEADY else int(signf(now)) * (2 if absf(now) > STEEP else 1)

# Shown next to the stage's goal.
func slope_text() -> String:
	return "steady" if arrows() == 0 else "more coming" if arrows() > 0 else "calming down"

func _spot(seconds: float) -> Vector2:
	var height: float = spawner.rate_at(maxf(spawner.stage_time + seconds, 0.0)) / _top
	return Vector2(PLOT.position.x + (seconds + PAST) / (PAST + AHEAD) * PLOT.size.x, PLOT.end.y - height * PLOT.size.y)

func _draw() -> void:
	if spawner == null:
		return
	draw_style_box(Look.panel(Color(Look.INK, 0.88), Look.EDGE, 2, 8), Rect2(Vector2.ZERO, size))
	# One bar a second: the enemies on their way. What has already come is dimmer.
	var time: float = spawner.stage_time
	for i in range(maxi(ceili(time - PAST), 0), floori(time + AHEAD) + 1):
		var top := _spot(i - time)
		draw_rect(Rect2(top.x - 1.5, top.y, 3.0, PLOT.end.y - top.y), Color(Look.THREAT, 0.25 if i < time else 0.75))
	var curve: PackedVector2Array = []
	for i in 61:
		curve.append(_spot(AHEAD * i / 60.0))
	draw_polyline(curve, Look.BONE, 2.0, true)
	var now := _spot(0.0)
	draw_line(Vector2(now.x, PLOT.position.y - 4.0), Vector2(now.x, PLOT.end.y + 4.0), Color(Look.MINT, 0.6), 1.5)
	var sign_count := arrows()
	var color := Look.HOT if sign_count > 0 else Look.MINT if sign_count < 0 else Look.BONE
	var way := (_spot(0.5) - _spot(-0.5)).normalized() * 24.0
	Art.arrow(self, now - way * 0.7, now + way * 1.3, color, 4.0)
	draw_circle(now, 6.0, Look.INK)
	draw_circle(now, 4.0, Look.BONE)
	# The same as a sign, so it doesn't take a close look: one or two arrows, or a bar.
	var middle := Vector2(PLOT.position.x / 2.0, size.y / 2.0)
	if sign_count == 0:
		draw_rect(Rect2(middle - Vector2(8, 2), Vector2(16, 4)), color)
	for i in absi(sign_count):
		var down := -signf(sign_count)
		var tip := middle + Vector2(0, down * 5.0 + (i - (absi(sign_count) - 1) / 2.0) * 13.0)
		draw_polyline([tip + Vector2(-9, -down * 9.0), tip, tip + Vector2(9, -down * 9.0)], color, 5.0)
