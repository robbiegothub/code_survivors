extends Node2D

# The Linear Algebra goal. Each round puts a grid on the map with a target and two arrows,
# a and b. Running over a pad adds or takes away one step of an arrow, and the round is
# solved when the steps end on the target: a linear combination, found on foot.
#
# In a round with a "swap", both arrows lie on one line and can't reach the target. After a
# few tries a new b appears nearby to fetch. The rounds themselves are in stages.gd.

signal said(title: String, hint: String)
signal acted(what: String)  # open, step_a, step_b, refuse, solve, new_arrow or pick_up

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
const COLORS := [Color(0.75, 0.65, 1.0), Color(0.4, 0.95, 0.75)]
const TARGET_COLOR := Color(1.0, 0.6, 0.35)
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

# --- Drawing (placeholder look) ---

# Grid coordinates have y pointing up, as in maths.
func _spot(cell: Vector2i) -> Vector2:
	return Vector2(cell.x, -cell.y) * CELL

func _draw() -> void:
	if not is_open:
		return
	var half := Vector2(GRID) * CELL + Vector2.ONE * 14.0
	draw_rect(Rect2(-half, half * 2.0), Color(0.04, 0.07, 0.1, 0.88))
	for x in range(-GRID.x, GRID.x + 1):
		draw_line(_spot(Vector2i(x, -GRID.y)), _spot(Vector2i(x, GRID.y)), Color(1, 1, 1, 0.35 if x == 0 else 0.13), 1.5)
	for y in range(-GRID.y, GRID.y + 1):
		draw_line(_spot(Vector2i(-GRID.x, y)), _spot(Vector2i(GRID.x, y)), Color(1, 1, 1, 0.35 if y == 0 else 0.13), 1.5)

	var target := _spot(rounds[solved]["target"])
	draw_arc(target, 13.0, 0.0, TAU, 28, TARGET_COLOR, 3.5)
	draw_circle(target, 4.0, TARGET_COLOR)

	var from := Vector2i.ZERO
	for arrow in 2:
		var step: Vector2i = arrows[arrow] * signi(counts[arrow])
		for i in absi(counts[arrow]):
			_draw_arrow(self, _spot(from), _spot(from + step), arrow)
			from += step
	draw_circle(_spot(tip()), 6.0, Color.WHITE)

	for i in PADS.size():
		var pad: Dictionary = PADS[i]
		var color: Color = COLORS[pad["arrow"]]
		draw_circle(pad["at"], PAD_RADIUS, Color(0.04, 0.07, 0.1, 0.88))
		draw_arc(pad["at"], PAD_RADIUS, 0.0, TAU, 40, color, 5.0 if i == _on_pad else 2.5)
		_draw_text(self, pad["at"] + Vector2(0, -8), ("+" if pad["step"] > 0 else "-") + NAMES[pad["arrow"]], 20, color)
		# Which way this step goes.
		var way: Vector2 = Vector2(arrows[pad["arrow"]].x, -arrows[pad["arrow"]].y).normalized() * 13.0 * pad["step"]
		_draw_arrow(self, pad["at"] + Vector2(0, 14) - way, pad["at"] + Vector2(0, 14) + way, pad["arrow"])
	_draw_text(self, Vector2(0, half.y + 22), _sum_text(), 20, Color.WHITE)

# a is a solid line and b a dashed one, so they don't depend on colour.
func _draw_arrow(on: Node2D, from: Vector2, to: Vector2, arrow: int) -> void:
	var color: Color = COLORS[arrow]
	var forward := from.direction_to(to)
	var neck := to - forward * 9.0
	if arrow == 0:
		on.draw_line(from, neck, color, 4.0)
	else:
		on.draw_dashed_line(from, neck, color, 4.0, 6.0)
	on.draw_colored_polygon([to, neck + forward.orthogonal() * 7.0, neck - forward.orthogonal() * 7.0], color)

func _draw_text(on: Node2D, middle: Vector2, text: String, size: int, color: Color) -> void:
	var at := middle + Vector2(-100, size * 0.35)
	on.draw_string_outline(ThemeDB.fallback_font, at, text, HORIZONTAL_ALIGNMENT_CENTER, 200, size, 6, Color(0.02, 0.04, 0.06))
	on.draw_string(ThemeDB.fallback_font, at, text, HORIZONTAL_ALIGNMENT_CENTER, 200, size, color)

# The new arrow, and a pointer at the edge of the screen to whatever is out of sight.
func _draw_marker() -> void:
	if not is_open:
		return
	if new_arrow_at != null:
		var at := to_local(new_arrow_at)
		var way: Vector2 = Vector2(rounds[solved]["swap"].x, -rounds[solved]["swap"].y).normalized() * 20.0
		_marker.draw_circle(at, 34.0, Color(0.04, 0.07, 0.1, 0.88))
		_marker.draw_arc(at, 34.0, 0.0, TAU, 40, COLORS[1], 3.0)
		_draw_arrow(_marker, at - way, at + way, 1)
	var goal: Vector2 = new_arrow_at if new_arrow_at != null else global_position
	var screen: Rect2 = get_viewport().get_canvas_transform().affine_inverse() * get_viewport().get_visible_rect()
	var inside := screen.grow(-MARKER_MARGIN)
	if inside.has_point(goal):
		return
	var spot := to_local(goal.clamp(inside.position, inside.end))
	var forward := spot.direction_to(to_local(goal))
	_marker.draw_circle(spot, 26.0, Color(0.04, 0.07, 0.1, 0.88))
	_marker.draw_arc(spot, 26.0, 0.0, TAU, 32, TARGET_COLOR, 3.0)
	_marker.draw_colored_polygon([spot + forward * 16.0, spot - forward * 9.0 + forward.orthogonal() * 11.0, spot - forward * 9.0 - forward.orthogonal() * 11.0], TARGET_COLOR)
