extends Node2D

# The Linear Algebra goal. Each round puts a grid on the map with a target and two arrows,
# a and b. Running over a pad adds or takes away one step of an arrow, and the round is
# solved when the steps end on the target: a linear combination, found on foot.
#
# In a round with a "swap", both arrows lie on one line and can't reach the target. After a
# few tries a new b appears nearby to fetch. The rounds themselves are in stages.gd.

signal said(title: String, hint: String)
signal acted(what: String)  # open, step_a, step_b, refuse, solve, new_arrow or pick_up

const Look := preload("res://Scripts/look.gd")
const KeyStyle := preload("res://Scripts/key_style.gd")
const AoeFlash := preload("res://Scripts/aoe_flash.gd")

const CELL := 36.0
const GRID := Vector2i(4, 3)             # cells from the middle to each edge
const PAD_RADIUS := 38.0
const PADS := [                          # beside the grid, so all of it stays in view
	{ "arrow": 0, "step": -1, "at": Vector2(-215, -70) },
	{ "arrow": 0, "step": 1, "at": Vector2(215, -70) },
	{ "arrow": 1, "step": -1, "at": Vector2(-215, 70) },
	{ "arrow": 1, "step": 1, "at": Vector2(215, 70) },
]
const NAMES := ["a", "b"]
const COLORS := [Color("73bfff"), Color("ffcf7a")]  # blue and yellow stay apart for color blind players
const TARGET_COLOR := Look.MINT
const OPEN_DISTANCE := 420.0             # how far from the player a new grid appears
const TRIES_BEFORE_SWAP := 3
const PICKUP_RADIUS := 50.0
const PUSH_RANGE := 500.0                # solving a round buys some room
const PUSH_DISTANCE := 160.0
const MARKER_MARGIN := 70.0              # from the edge of the screen

var rounds: Array = []
var solved := 0
var is_open := false
var arrows: Array = [Vector2i.ZERO, Vector2i.ZERO]
var counts: Array = [0, 0]               # steps taken of each arrow
var new_arrow_at: Variant = null         # where the replacement b lies, if there is one
var _tries := 0
var _on_pad := -1
var _marker := Node2D.new()

@onready var _player: Node2D = get_tree().get_first_node_in_group("player")
@onready var _spawner: Node = get_parent().get_node("Spawner")

func _ready() -> void:
	_marker.z_index = 20
	_marker.draw.connect(_draw_marker)
	add_child(_marker)
	visible = false

# Start over with these rounds, or with none for a stage that has another goal.
func begin(new_rounds: Array) -> void:
	rounds = new_rounds
	solved = 0
	_close()

func _physics_process(_delta: float) -> void:
	if solved >= rounds.size():
		return
	if not is_open:
		if _spawner.stage_time >= rounds[solved]["from"]:
			_open(_player.global_position + Vector2.from_angle(randf() * TAU) * OPEN_DISTANCE)
		return
	if new_arrow_at != null and _player.global_position.distance_to(new_arrow_at) <= PICKUP_RADIUS:
		_take_new_arrow()
	var pad := _pad_under_player()
	if pad != _on_pad:
		_on_pad = pad
		if pad >= 0:
			press(pad)
	_marker.queue_redraw()

func goal_text() -> String:
	if solved >= rounds.size():
		return ""
	if not is_open:
		var left := maxi(ceili(rounds[solved]["from"] - _spawner.stage_time), 0)
		return "Puzzle %d of %d opens in %02d:%02d" % [solved + 1, rounds.size(), left / 60, left % 60]
	if new_arrow_at != null:
		return "Puzzle %d of %d: fetch the new b" % [solved + 1, rounds.size()]
	return "Puzzle %d of %d: reach the target" % [solved + 1, rounds.size()]

# Where the steps taken so far lead.
func tip() -> Vector2i:
	return arrows[0] * counts[0] + arrows[1] * counts[1]

func press(pad: int) -> void:
	var arrow: int = PADS[pad]["arrow"]
	var to: Vector2i = tip() + arrows[arrow] * PADS[pad]["step"]
	_tries += 1
	if absi(to.x) <= GRID.x and absi(to.y) <= GRID.y:
		counts[arrow] += PADS[pad]["step"]
		acted.emit("step_" + NAMES[arrow])
	else:
		acted.emit("refuse")
	if tip() == rounds[solved]["target"]:
		_solve()
	elif rounds[solved].has("swap") and arrows[1] != rounds[solved]["swap"] and new_arrow_at == null and _tries >= TRIES_BEFORE_SWAP:
		_offer_new_arrow()
	queue_redraw()

func _open(at: Vector2) -> void:
	is_open = true
	visible = true
	global_position = at
	arrows = [rounds[solved]["a"], rounds[solved]["b"]]
	counts = [0, 0]
	_tries = 0
	_on_pad = _pad_under_player()
	said.emit(rounds[solved]["title"], rounds[solved]["hint"])
	acted.emit("open")
	queue_redraw()

func _close() -> void:
	is_open = false
	visible = false
	new_arrow_at = null

func _solve() -> void:
	said.emit("Solved: %s" % _sum_text(), rounds[solved]["lesson"])
	acted.emit("solve")
	for enemy in get_tree().get_nodes_in_group("enemies"):
		var offset: Vector2 = enemy.global_position - _player.global_position
		if offset.length() <= PUSH_RANGE:
			enemy.push_by(offset.normalized() * PUSH_DISTANCE)
	var flash := AoeFlash.new()
	flash.position = _player.global_position
	flash.radius = PUSH_RANGE
	flash.color = TARGET_COLOR
	get_parent().get_node("Projectiles").add_child(flash)
	solved += 1
	_close()

func _offer_new_arrow() -> void:
	# On the far side of the grid from the player, clear of the pads.
	var away := (global_position - _player.global_position).normalized()
	new_arrow_at = global_position + (away if away != Vector2.ZERO else Vector2.UP) * 380.0
	said.emit("a and b lie on one line", "They can never reach the target. Fetch a new b!")
	acted.emit("new_arrow")

func _take_new_arrow() -> void:
	arrows[1] = rounds[solved]["swap"]
	counts = [0, 0]
	new_arrow_at = null
	said.emit("b points another way now", "Together, a and b can reach every point again.")
	acted.emit("pick_up")
	queue_redraw()

func _pad_under_player() -> int:
	for i in PADS.size():
		if _player.global_position.distance_to(global_position + PADS[i]["at"]) <= PAD_RADIUS:
			return i
	return -1

func _sum_text() -> String:
	return "%da %s %db" % [counts[0], "-" if counts[1] < 0 else "+", absi(counts[1])]

# --- Drawing ---

# Grid coordinates have y pointing up, as in maths.
func _spot(cell: Vector2i) -> Vector2:
	return Vector2(cell.x, -cell.y) * CELL

# A screen in the board, with a key on each side of it for every step you can take.
func _draw() -> void:
	if not is_open:
		return
	var half := Vector2(GRID) * CELL + Vector2.ONE * 16.0
	for i in PADS.size():  # wires from the keys to the screen
		var at: Vector2 = PADS[i]["at"]
		for lane in [-8.0, 0.0, 8.0]:
			draw_line(at + Vector2(0, lane), Vector2(signf(at.x) * half.x, at.y + lane), Color(COLORS[PADS[i]["arrow"]], 0.55), 2.5)
	draw_style_box(Look.panel(Color(Look.INK, 0.94), Look.EDGE, 3, 14), Rect2(-half, half * 2.0))
	for x in range(-GRID.x, GRID.x + 1):
		draw_line(_spot(Vector2i(x, -GRID.y)), _spot(Vector2i(x, GRID.y)), Color(Look.DIM, 0.75 if x == 0 else 0.22), 2.0 if x == 0 else 1.5)
	for y in range(-GRID.y, GRID.y + 1):
		draw_line(_spot(Vector2i(-GRID.x, y)), _spot(Vector2i(GRID.x, y)), Color(Look.DIM, 0.75 if y == 0 else 0.22), 2.0 if y == 0 else 1.5)
	_draw_sum(self, 1.0)

	for i in PADS.size():
		var pad: Dictionary = PADS[i]
		var down := i == _on_pad
		var color: Color = COLORS[pad["arrow"]]
		var key := KeyStyle.new()
		key.face = Color("4a6b76") if down else Color("34505a")
		key.side = Color("253c45")
		key.front = Color("172830")
		key.pressed = down
		var box := Rect2(pad["at"] - Vector2(36, 34), Vector2(72, 72))
		draw_style_box(key, box)
		var middle: Vector2 = pad["at"] + Vector2(0, 5 if down else 0)
		_draw_text(self, middle + Vector2(0, -14), ("+" if pad["step"] > 0 else "-") + NAMES[pad["arrow"]], 22, color)
		# Which way this step goes.
		var way: Vector2 = Vector2(arrows[pad["arrow"]].x, -arrows[pad["arrow"]].y).normalized() * 15.0 * pad["step"]
		draw_arrow(self, middle + Vector2(0, 11) - way, middle + Vector2(0, 11) + way, pad["arrow"])
	var text := Rect2(-52, half.y + 8, 104, 30)
	draw_style_box(Look.panel(Color(Look.INK, 0.94), Look.EDGE, 2, 8), text)
	_draw_text(self, text.get_center() + Vector2(0, -1), _sum_text(), 20, Look.BONE)

# The target, and the steps taken so far.
func _draw_sum(on: Node2D, alpha: float) -> void:
	var edge := Color(Look.INK, floorf(alpha))  # a faint copy has no outlines, or it would dull the one below
	var target := _spot(rounds[solved]["target"])
	for turn in 4:
		var corner: PackedVector2Array = []
		for point: Vector2 in [Vector2(5, -14), Vector2(10, -14), Vector2(14, -10), Vector2(14, -5)]:
			corner.append(target + point.rotated(turn * PI / 2.0))
		on.draw_polyline(corner, edge, 7.0)
		on.draw_polyline(corner, Color(TARGET_COLOR, alpha), 3.5)
	on.draw_colored_polygon([target + Vector2(0, -5), target + Vector2(5, 0), target + Vector2(0, 5), target + Vector2(-5, 0)], Color(TARGET_COLOR, alpha))

	var from := Vector2i.ZERO
	for arrow in 2:
		var step: Vector2i = arrows[arrow] * signi(counts[arrow])
		for i in absi(counts[arrow]):
			draw_arrow(on, _spot(from), _spot(from + step), arrow, 1.0, alpha, alpha == 1.0)
			from += step
	on.draw_circle(_spot(tip()), 8.0, edge)
	on.draw_circle(_spot(tip()), 5.5, Color(Look.BONE, alpha))

# a is a solid line and b a dashed one, so they don't depend on colour. The boss draws its
# two arrows with this as well.
static func draw_arrow(on: Node2D, from: Vector2, to: Vector2, arrow: int, size := 1.0, alpha := 1.0, outlined := true) -> void:
	var color := Color(COLORS[arrow], alpha)
	var forward := from.direction_to(to)
	var neck := to - forward * 10.0 * size
	var side := forward.orthogonal() * 7.0 * size
	if outlined:
		on.draw_line(from, neck, Color(Look.INK, alpha), 8.0 * size)
		on.draw_colored_polygon([to + forward * 3.5 * size, neck + side * 1.45 - forward * 1.8 * size, neck - side * 1.45 - forward * 1.8 * size], Color(Look.INK, alpha))
	if arrow == 0:
		on.draw_line(from, neck, color, 4.5 * size)
	else:
		on.draw_dashed_line(from, neck, color, 4.5 * size, 6.0 * size)
	on.draw_colored_polygon([to, neck + side, neck - side], color)

func _draw_text(on: Node2D, middle: Vector2, text: String, size: int, color: Color) -> void:
	var at := middle + Vector2(-100, size * 0.35)
	on.draw_string_outline(ThemeDB.fallback_font, at, text, HORIZONTAL_ALIGNMENT_CENTER, 200, size, 6, Look.INK)
	on.draw_string(ThemeDB.fallback_font, at, text, HORIZONTAL_ALIGNMENT_CENTER, 200, size, color)

# Above the enemies: a faint copy of the sum, so a crowd can't hide it, the new arrow, and
# a pointer at the edge of the screen to whatever is out of sight.
func _draw_marker() -> void:
	if not is_open:
		return
	_draw_sum(_marker, 0.45)
	if new_arrow_at != null:
		var at := to_local(new_arrow_at)
		var way: Vector2 = Vector2(rounds[solved]["swap"].x, -rounds[solved]["swap"].y).normalized() * 21.0
		_marker.draw_style_box(Look.panel(Color(Look.INK, 0.9), COLORS[1], 3, 14), Rect2(at - Vector2.ONE * 34.0, Vector2.ONE * 68.0))
		draw_arrow(_marker, at - way, at + way, 1, 1.2)
	var goal: Vector2 = new_arrow_at if new_arrow_at != null else global_position
	var screen: Rect2 = get_viewport().get_canvas_transform().affine_inverse() * get_viewport().get_visible_rect()
	var inside := screen.grow(-MARKER_MARGIN).grow_side(SIDE_TOP, -30.0)  # clear of the kill counter
	if inside.has_point(goal):
		return
	var spot := to_local(goal.clamp(inside.position, inside.end))
	var forward := spot.direction_to(to_local(goal))
	_marker.draw_style_box(Look.panel(Color(Look.INK, 0.9), TARGET_COLOR, 3, 12), Rect2(spot - Vector2.ONE * 26.0, Vector2.ONE * 52.0))
	_marker.draw_colored_polygon([spot + forward * 16.0, spot - forward * 9.0 + forward.orthogonal() * 12.0, spot - forward * 4.0, spot - forward * 9.0 - forward.orthogonal() * 12.0], TARGET_COLOR)
