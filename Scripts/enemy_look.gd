extends Sprite2D

# An enemy's picture: hovers, glitches, flinches when it's hit, and shows when it's asleep or
# leaking memory.

const Look := preload("res://Scripts/look.gd")
const GLITCH_SECONDS := 0.09

@export var glitches: Array[Texture2D] = []  # shown for a moment every now and then
@export var hover := 1.5                     # pixels up and down

const FEET := 18.0    # it squashes down onto these

var _time := randf() * TAU
var _next_glitch := randf_range(0.2, 1.5)
var _had_status := false
var _flinching := false
var _usual_scale: Vector2

@onready var _normal := texture
@onready var _enemy: Node2D = get_parent()

func _process(delta: float) -> void:
	var asleep: bool = _enemy.is_asleep()
	if not asleep:
		_time += delta
		offset.y = 0.0 if Settings.reduce_motion else sin(_time * 3.0) * hover / Look.ART_SCALE
		if not glitches.is_empty():
			_glitch(delta)
	_flinch()
	var has_status: bool = asleep or _enemy.is_leaking()
	if has_status or _had_status:
		queue_redraw()
	_had_status = has_status

func _flinch() -> void:
	var hit: bool = _enemy._flinch > 0.0
	if hit and not _flinching:
		_usual_scale = scale
	if hit:
		var squash: Vector2 = _enemy.flinch_squash()
		scale = _usual_scale * squash
		position = _enemy.flinch_offset() + Vector2(0, FEET * (1.0 - squash.y))
	elif _flinching:
		scale = _usual_scale
		position = Vector2.ZERO
	_flinching = hit

func _glitch(delta: float) -> void:
	_next_glitch -= delta
	if _next_glitch > 0.0:
		return
	if texture == _normal and not Settings.reduce_flashing:
		texture = glitches.pick_random()
		_next_glitch = GLITCH_SECONDS
	else:
		texture = _normal
		_next_glitch = randf_range(0.3, 1.8)

func _draw() -> void:
	draw_set_transform(Vector2.ZERO, -rotation, Vector2.ONE / scale)  # back to the enemy's own pixels
	if _enemy.is_asleep():
		for z: Vector3 in [Vector3(12, -26, 8), Vector3(24, -36, 6)]:
			var at := Vector2(z.x, z.y)
			var points: PackedVector2Array = [at, at + Vector2(z.z, 0), at + Vector2(0, z.z), at + Vector2(z.z, z.z)]
			draw_polyline(points, Look.INK, 5.0)
			draw_polyline(points, Color(2.2, 1.6, 1.0), 2.0)  # white once the enemy's blue tint is on it
	if _enemy.is_leaking():
		for i in 5:  # small blocks of memory falling out
			var fall := fposmod(Time.get_ticks_msec() / 700.0 + i * 0.37, 1.0)
			var block := Rect2(-10.0 + i * 4.6, 12.0 + fall * 22.0, 4.0, 4.0)
			draw_rect(block.grow(1.0), Color(Look.INK, 1.0 - fall))
			draw_rect(block, Color(1.1, 1.0, 1.0, 1.0 - fall))
