extends Node2D

# Draws the hero: someone small and shy living under a keyboard key. Waddles, blinks, looks
# where it's going, jumps when hurt, and ducks under the key while a shield is up.

const Look := preload("res://Scripts/look.gd")
const KEY := preload("res://Assets/art/hero_key.svg")
const BODY := preload("res://Assets/art/hero_body.svg")
const FOOT := preload("res://Assets/art/hero_foot.svg")
const EYE := preload("res://Assets/art/hero_eye.svg")
const PUPIL := preload("res://Assets/art/hero_pupil.svg")

const FLOOR := 26.0                 # from the player's centre down to its feet
const STEP_LENGTH := 0.045          # radians of waddle per pixel walked
const BLINK_SECONDS := 0.12
const FRIGHT_SECONDS := 0.3
const KEY_TILT := deg_to_rad(-4.0)

var _feet: Array[Sprite2D] = []
var _eyes: Array[Sprite2D] = []
var _pupils: Array[Sprite2D] = []
var _top := Node2D.new()            # everything above the feet; leans from side to side
var _key: Sprite2D
var _time := 0.0
var _walk := 0.0
var _stride := 0.0                  # 0 standing, 1 walking
var _duck := 0.0                    # 1 when the key is all the way down
var _fright := 0.0                  # 1 when just hurt, fading to 0
var _blink_in := 2.0
var _glance := Vector2.ZERO
var _look := Vector2.ZERO

@onready var _player: CharacterBody2D = get_parent()

func _ready() -> void:
	scale = Vector2.ONE / _player.scale  # work in ordinary pixels
	for side in [-1.0, 1.0]:
		_feet.append(_add(self, FOOT, Vector2(side * 7.0, FLOOR)))
	_top.position.y = FLOOR
	add_child(_top)
	_add(_top, BODY, Vector2(0, -FLOOR))
	for side in [-1.0, 1.0]:
		_eyes.append(_add(_top, EYE, Vector2(side * 6.8, 14.0 - FLOOR)))
		_pupils.append(_add(_top, PUPIL, Vector2.ZERO))
	_key = _add(_top, KEY, Vector2.ZERO)
	_player.took_damage.connect(func() -> void: _fright = 1.0)

func _add(to: Node, art: Texture2D, at: Vector2) -> Sprite2D:
	var part := Sprite2D.new()
	part.texture = art
	part.scale = Vector2.ONE * Look.ART_SCALE
	part.position = at
	to.add_child(part)
	return part

func _process(delta: float) -> void:
	_time += delta
	var velocity := _player.velocity
	var walking: bool = velocity.length() > 10.0 and not _player._dead
	_walk += velocity.length() * delta * STEP_LENGTH
	_stride = move_toward(_stride, 1.0 if walking else 0.0, delta * 8.0)
	_duck = move_toward(_duck, 1.0 if _player.has_shield or _player._dead else 0.0, delta * 8.0)
	_fright = move_toward(_fright, 0.0, delta / FRIGHT_SECONDS)

	var sway := sin(_walk) * _stride
	for i in 2:
		var swing := sway if i == 0 else -sway
		var tucked := 4.0 * _duck * (1.0 - _stride)
		_feet[i].position = Vector2((i * 2 - 1) * 7.0 + cos(_walk) * 2.0 * _stride, FLOOR - maxf(swing, 0.0) * 5.0 - tucked)
	_top.rotation = sway * 0.09
	_top.position.y = FLOOR - absf(sway) * 2.0
	_top.modulate = Color.WHITE.lerp(Color(1.5, 0.6, 0.7), _fright)
	var breath := sin(_time * 2.4) * 0.7 * (1.0 - _stride)
	_key.position.y = -FLOOR + breath + _duck * 9.0 - _fright * 8.0
	_key.rotation = KEY_TILT * (1.0 - _duck)

	_blink_in -= delta
	if _blink_in < -BLINK_SECONDS:
		_blink_in = randf_range(1.5, 4.5)
		_glance = Vector2(randf_range(-1.0, 1.0), 0.0)
	var shut: bool = _blink_in < 0.0 or _player._dead
	_look = _look.lerp(velocity.normalized() if walking else _glance, minf(delta * 10.0, 1.0))
	for i in 2:
		_eyes[i].scale.y = Look.ART_SCALE * (0.2 if shut else 1.0)
		_pupils[i].visible = not shut
		_pupils[i].position = _eyes[i].position + Vector2(_look.x * 1.9, 0.8 + _look.y * 1.4)

func _draw() -> void:
	draw_set_transform(Vector2(0, FLOOR + 3.0), 0.0, Vector2(1.0, 0.2))
	draw_circle(Vector2.ZERO, 17.0, Color(0.01, 0.03, 0.04, 0.5))
