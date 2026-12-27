extends "res://Scripts/enemy.gd"

# Halves its distance to the player with every jump, the way binary search halves what's
# left to look through. It marks where it will land first, so the player can move.

signal acted(what: String)  # mark or jump

const Look := preload("res://Scripts/look.gd")
const JUMP_SECONDS := 1.6
const WARN_SECONDS := 0.5
const TOO_CLOSE := 70.0     # near enough to just walk

var _jump_in := JUMP_SECONDS
var _landing: Variant = null
var _marker := Node2D.new()

func _ready() -> void:
	super()
	_marker.z_index = 2
	_marker.draw.connect(_draw_marker)
	add_child(_marker)

func _physics_process(delta: float) -> void:
	super(delta)
	if _dead or _sleep_time > 0.0:
		return
	_jump_in -= delta
	if _landing == null and _jump_in <= WARN_SECONDS and global_position.distance_to(_player.global_position) > TOO_CLOSE:
		_landing = global_position.lerp(_player.global_position, 0.5)
		acted.emit("mark")
	if _jump_in <= 0.0:
		_jump_in = JUMP_SECONDS
		if _landing != null:
			global_position = _landing
			_landing = null
			acted.emit("jump")
	$Sprite2D.flip_h = _player.global_position.x < global_position.x  # the lit half faces the player
	_marker.queue_redraw()

# On a layer of its own, above every enemy and shot, so that nothing hides it.
func _draw_marker() -> void:
	if _landing == null:
		return
	# Where it will land: brackets that close in, on a path that shows it's halfway to you.
	var spot := to_local(_landing)
	var along := spot.normalized()
	var left := clampf(_jump_in / WARN_SECONDS, 0.0, 1.0)
	for i in range(2, int(spot.length() / 14.0)):
		_marker.draw_line(along * i * 14.0, along * (i * 14.0 + 7.0), Look.HOT, 2.5)
	var reach := 17.0 + 12.0 * left
	_marker.draw_circle(spot, 17.0, Color(Look.THREAT, 0.4))
	for side in [-1.0, 1.0]:
		var bracket: PackedVector2Array = [spot + Vector2(side * (reach - 7.0), -reach), spot + Vector2(side * reach, -reach + 7.0),
			spot + Vector2(side * reach, reach - 7.0), spot + Vector2(side * (reach - 7.0), reach)]
		_marker.draw_polyline(bracket, Look.INK, 7.0)
		_marker.draw_polyline(bracket, Look.HOT, 3.5)
