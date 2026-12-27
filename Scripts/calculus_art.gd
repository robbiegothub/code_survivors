extends RefCounted

# Drawing for the Calculus stage's enemies. Everything here is static and takes the canvas to draw
# on, so call it from a _draw.

const Look := preload("res://Scripts/look.gd")
const BARREL := preload("res://Assets/art/asymptote_barrel.svg")
const LIGHT := Color("ff8c9a")
const DARK := Color("93264f")

# --- Derivative ---

# Under its picture: the rail it rides on, tilted the way it's heading.
static func draw_rail(canvas: CanvasItem, heading: Vector2) -> void:
	arrow(canvas, -heading * 23.0, heading * 27.0, LIGHT, 5.0)

# Where it will cut the player off, if they keep going the way they are. `left`: 1 far off, 0 there.
static func draw_forecast(canvas: CanvasItem, player: Vector2, spot: Vector2, left: float) -> void:
	var way := player.direction_to(spot)
	var gap := player.distance_to(spot)
	var at := 34.0
	while at < gap - 22.0:  # chevrons along the player's own line
		var tip := player + way * at
		var side := way.orthogonal() * 5.0
		canvas.draw_polyline([tip - way * 5.0 + side, tip, tip - way * 5.0 - side], Color(Look.HOT, 0.75), 2.5)
		at += 13.0
	var size := 13.0 + 9.0 * left
	var diamond: PackedVector2Array = [spot + Vector2(0, -size), spot + Vector2(size, 0), spot + Vector2(0, size), spot + Vector2(-size, 0), spot + Vector2(0, -size)]
	canvas.draw_colored_polygon(diamond.slice(0, 4), Color(Look.THREAT, 0.3))
	canvas.draw_polyline(diamond, Look.INK, 6.0)
	canvas.draw_polyline(diamond, Look.HOT, 3.0)
	for arm in [Vector2(5, 5), Vector2(5, -5)]:
		canvas.draw_line(spot - arm, spot + arm, Look.HOT, 3.0)

# --- Riemann Sum ---

# Bars under a curve, one more at each step. `amount`: 0 new, 1 as big as it gets. No picture needed.
static func draw_riemann_sum(canvas: CanvasItem, amount: float) -> void:
	var count := 3 + roundi(8.0 * amount)
	var tall := 24.0 + 34.0 * amount
	var wide := 7.0 - amount
	var shape: Array[Rect2] = []
	for i in count:
		var x := (i - (count - 1) / 2.0) * wide
		var height := tall * (0.42 + 0.58 * sin(PI * (i + 0.8) / (count + 0.6)))
		shape.append(Rect2(x - wide / 2.0, 14.0 - height, wide, height))
	var half := count * wide / 2.0
	canvas.draw_colored_polygon([Vector2(-half, 17), Vector2(half, 17), Vector2(half + 3, 20), Vector2(half, 23), Vector2(-half, 23), Vector2(-half - 3, 20)], Color("03070a", 0.5))
	for column in shape:
		canvas.draw_rect(column.grow(2.0), Look.INK)
	for i in count:
		var column := shape[i]
		canvas.draw_rect(column, Look.THREAT if i % 2 == 0 else Color("c93a5b"))
		canvas.draw_rect(Rect2(column.position, Vector2(wide, 5)), LIGHT)
		canvas.draw_rect(Rect2(column.position.x, 11, wide, 3), DARK)
	var slit := Rect2(-6.0 - 5.0 * amount, 1.0 - 3.0 * amount, 12.0 + 10.0 * amount, 3.0 + 1.5 * amount)
	canvas.draw_rect(slit.grow(1.8), Color("3d1230"))
	canvas.draw_rect(slit, Look.HOT)

# --- Asymptote ---

# Over its picture: the barrel, and in front of it the line it never crosses. `ready`: 1 just before it shoots.
static func draw_barrel(canvas: CanvasItem, aim: Vector2, ready: float) -> void:
	canvas.draw_set_transform(Vector2(0, -7), aim.angle(), Vector2.ONE * Look.ART_SCALE)
	canvas.draw_texture(BARREL, -BARREL.get_size() / 2.0)
	canvas.draw_set_transform(Vector2.ZERO)
	var middle := Vector2(0, -7) + aim * 44.0
	var side := aim.orthogonal()
	for i in range(-2, 3):
		canvas.draw_line(middle + side * (i * 11.0 - 3.5), middle + side * (i * 11.0 + 3.5), Color(Look.HOT, 0.35 + 0.6 * ready), 3.0)

# --- Divergence's terms ---

# Something to catch: round, cool and marked with a plus. The ring runs down, and near the end the
# term comes apart in two, which is what a missed one does. `left`: 1 new, 0 gone.
static func draw_term(canvas: CanvasItem, left: float) -> void:
	var apart := clampf(1.0 - left / 0.35, 0.0, 1.0)
	canvas.draw_circle(Vector2.ZERO, 25.0, Color(Look.MINT, 0.12))
	canvas.draw_arc(Vector2.ZERO, 21.0, 0.0, TAU, 32, Color(Look.INK, 0.8), 6.0)
	canvas.draw_arc(Vector2.ZERO, 21.0, -PI / 2.0, -PI / 2.0 + TAU * left, 32, Look.HOT if apart > 0.0 else Look.MINT_LIGHT, 3.0)
	for side: float in [-1.0, 1.0]:
		var at := Vector2(side * 7.0 * apart, 0)
		canvas.draw_colored_polygon(_half(at, 15.0, side), Look.INK)
	for side: float in [-1.0, 1.0]:
		var at := Vector2(side * 7.0 * apart, 0)
		canvas.draw_colored_polygon(_half(at, 12.5, side), Color("5cc4b8"))
		canvas.draw_colored_polygon(_half(at + Vector2(0, -1.5), 11.0, side), Look.MINT)
		canvas.draw_rect(Rect2(at.x + minf(0.0, side * 7.0), -3.2, 7.0, 3.6), Color("0d2a31"))
		canvas.draw_rect(Rect2(at.x + minf(0.0, side * 1.8), -8.4, 1.8, 14.0), Color("0d2a31"))

static func _half(at: Vector2, radius: float, side: float) -> PackedVector2Array:
	var points: PackedVector2Array = []
	for i in 13:
		points.append(at + Vector2.from_angle(-PI / 2.0 + side * PI * i / 12.0) * radius)
	return points

static func arrow(canvas: CanvasItem, from: Vector2, to: Vector2, color: Color, width: float) -> void:
	var way := from.direction_to(to)
	var neck := to - way * width * 2.2
	var side := way.orthogonal() * width * 1.7
	canvas.draw_line(from - way * 1.5, neck, Look.INK, width + 3.5)
	canvas.draw_colored_polygon([to + way * 3.0, neck + side * 1.45 - way * 1.5, neck - side * 1.45 - way * 1.5], Look.INK)
	canvas.draw_line(from, neck, color, width)
	canvas.draw_colored_polygon([to, neck + side, neck - side], color)
