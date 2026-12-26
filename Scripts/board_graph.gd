extends GraphEdit

# The block editor's board. Wires run like traces: straight, with 45-degree bends.

const STUB := 16.0      # how far a wire goes straight out of a block before it may turn
const BEND := 14.0

func _get_connection_line(from: Vector2, to: Vector2) -> PackedVector2Array:
	var stub := STUB * zoom
	var start := from + Vector2(stub, 0)
	var end := to - Vector2(stub, 0)
	var gap := end - start
	var corners: PackedVector2Array
	if gap.x >= absf(gap.y):      # one diagonal, near the end so that wires fan in
		corners = [from, Vector2(end.x - absf(gap.y), start.y), end, to]
		return corners
	if gap.x >= 0.0:              # steep: down the middle
		var x := start.x + gap.x / 2.0
		corners = [from, Vector2(x, start.y), Vector2(x, end.y), to]
	else:                         # the next block is behind: go round
		var y := start.y + gap.y / 2.0
		corners = [from, start, Vector2(start.x, y), Vector2(end.x, y), end, to]
	return _cut_corners(corners, BEND * zoom)

func _cut_corners(points: PackedVector2Array, cut: float) -> PackedVector2Array:
	var route: PackedVector2Array = [points[0]]
	for i in range(1, points.size() - 1):
		var before := points[i].distance_to(points[i - 1])
		var after := points[i].distance_to(points[i + 1])
		var here := minf(cut, minf(before, after) / 2.0)
		if here < 0.5:
			route.append(points[i])
			continue
		route.append(points[i].move_toward(points[i - 1], here))
		route.append(points[i].move_toward(points[i + 1], here))
	route.append(points[-1])
	return route
