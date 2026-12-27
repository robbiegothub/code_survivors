extends Node2D

# Draws the hero: someone small and shy living under a keyboard key. Waddles, blinks, looks
# where it's going, leans as it runs, kicks back when it fires, jumps when hurt, and ducks under the key while a shield is up. Follows the
# player when it's their child; anywhere else (on the menus) it does what `mood` says.

enum Mood { NORMAL, HAPPY, UNSURE, SAD, HIDING }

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
const LEAN := 0.1                   # radians at full speed
const KICK := 3.0                   # pixels
const NOD := 4.0                    # how far the key dips when XP arrives
const KEY_TILT := deg_to_rad(-4.0)

var mood := Mood.NORMAL
var looking := Vector2.ZERO          # on menus: which way it looks, if anywhere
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
var _lean := 0.0
var _kick := Vector2.ZERO           # away from its last shot, fading out
var _nod := 0.0                     # 1 when XP just arrived, fading to 0
var _blink_in := 2.0
var _glance := Vector2.ZERO
var _look := Vector2.ZERO
var _smile := Node2D.new()          # happy eyes

@onready var _player := get_parent() as CharacterBody2D

func _ready() -> void:
	if _player != null:
		scale = Vector2.ONE / _player.scale  # work in ordinary pixels
		_player.took_damage.connect(func() -> void: _fright = 1.0)
		_player.get_node("WeaponController").fired.connect(func(way: Vector2) -> void: _kick = (_kick - way).limit_length())
	for side in [-1.0, 1.0]:
		_feet.append(_add(self, FOOT, Vector2(side * 7.0, FLOOR)))
	_top.position.y = FLOOR
	add_child(_top)
	_add(_top, BODY, Vector2(0, -FLOOR))
	for side in [-1.0, 1.0]:
		_eyes.append(_add(_top, EYE, Vector2(side * 6.8, 14.0 - FLOOR)))
		_pupils.append(_add(_top, PUPIL, Vector2.ZERO))
	_smile.draw.connect(_draw_smile)
	_top.add_child(_smile)
	_key = _add(_top, KEY, Vector2.ZERO)

# XP arrived.
func catch_light() -> void:
	_nod = 0.7

func _add(to: Node, art: Texture2D, at: Vector2) -> Sprite2D:
	var part := Sprite2D.new()
	part.texture = art
	part.scale = Vector2.ONE * Look.ART_SCALE
	part.position = at
	to.add_child(part)
	return part

func _process(delta: float) -> void:
	_time += delta
	var velocity := _player.velocity if _player != null else Vector2.ZERO
	var dead: bool = _player != null and _player._dead
	var hiding: bool = dead or mood == Mood.HIDING or (_player != null and _player.has_shield)
	var walking: bool = velocity.length() > 10.0 and not dead
	_walk += velocity.length() * delta * STEP_LENGTH
	_stride = move_toward(_stride, 1.0 if walking else 0.0, delta * 8.0)
	_duck = move_toward(_duck, 1.0 if hiding else 0.45 if mood == Mood.SAD else 0.0, delta * 8.0)
	_fright = move_toward(_fright, 0.0, delta / FRIGHT_SECONDS)
	_nod = move_toward(_nod, 0.0, delta * 7.0)
	_kick = _kick.move_toward(Vector2.ZERO, delta * 7.0)
	_lean = lerpf(_lean, velocity.x / _player.speed * LEAN if _player != null else 0.0, minf(delta * 12.0, 1.0))

	var lively := 0.0 if Settings.reduce_motion else 1.0
	var sway := sin(_walk) * _stride * lively
	for i in 2:
		var swing := sway if i == 0 else -sway
		var tucked := 4.0 * _duck * (1.0 - _stride)
		_feet[i].position = Vector2((i * 2 - 1) * 7.0 + cos(_walk) * 2.0 * _stride * lively, FLOOR - maxf(swing, 0.0) * 5.0 - tucked)
	_top.rotation = sway * 0.09 + clampf(_lean, -LEAN * 1.5, LEAN * 1.5) * lively
	_top.position = Vector2(0, FLOOR - absf(sway) * 2.0) + _kick * KICK * lively
	_top.modulate = Color.WHITE.lerp(Color(1.5, 0.6, 0.7), _fright * (0.4 if Settings.reduce_flashing else 1.0))
	var breath := sin(_time * 2.4) * 0.7 * (1.0 - _stride) * lively
	_key.position.y = -FLOOR + breath + _duck * 9.0 + (_nod * NOD + _kick.length() * 2.0) * lively - _fright * 8.0 * lively
	_key.rotation = KEY_TILT * (1.0 - _duck)

	_smile.queue_redraw()
	_blink_in -= delta
	if _blink_in < -BLINK_SECONDS:
		_blink_in = randf_range(1.5, 4.5)
		_glance = Vector2(randf_range(-1.0, 1.0), 0.0)
	var shut: bool = _blink_in < 0.0 or dead or mood == Mood.HIDING
	_look = _look.lerp(velocity.normalized() if walking else Vector2(0, 1) if mood == Mood.SAD else looking if looking != Vector2.ZERO else _glance, minf(delta * 10.0, 1.0))
	for i in 2:
		_eyes[i].scale.y = Look.ART_SCALE * (0.2 if shut else 0.55 if mood == Mood.UNSURE else 1.0)
		_eyes[i].visible = mood != Mood.HAPPY
		_pupils[i].visible = not shut and mood != Mood.HAPPY
		_pupils[i].position = _eyes[i].position + Vector2(_look.x * 1.9, 0.8 + _look.y * 1.4)

func _draw_smile() -> void:
	if mood == Mood.HAPPY:
		for side in [-1.0, 1.0]:
			_smile.draw_arc(Vector2(side * 6.8, 17.5 - FLOOR), 4.0, PI * 1.1, PI * 1.9, 12, Look.MINT_LIGHT, 2.6, true)

func _draw() -> void:
	draw_set_transform(Vector2(0, FLOOR + 3.0), 0.0, Vector2(1.0, 0.2))
	draw_circle(Vector2.ZERO, 17.0, Color(0.01, 0.03, 0.04, 0.5))
