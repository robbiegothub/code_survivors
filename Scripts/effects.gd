extends Node2D

# What fights leave on the board: sparks, the pieces of fallen enemies, and the light that runs
# along the copper to the hero, which is the XP they just got. It only listens and draws, on a
# layer under everyone, so it never hides an enemy, an attack or a warning.

const Look := preload("res://Scripts/look.gd")

const MAX_PIECES := 90
const MAX_SPARKS := 80
const MAX_LIGHTS := 14
# How many enemies may brighten at once, and how many more each second, so that a big blast
# doesn't flash the whole screen.
const MAX_GLOWS := 14.0
const GLOWS_PER_SECOND := 90.0

const PIECE_SECONDS := 0.4
const PIECE_FALL := 330.0
const SPARK_SECONDS := 0.2
const LIGHT_SECONDS := 0.45
const CUTS := Vector2i(1, 4)   # columns and rows
const BOSS_CUTS := Vector2i(5, 5)
const BOSS_LIGHTS := 8
const BOSS_LIGHT_SECONDS := 1.1
const BOSS_LIGHT_LENGTH := 700.0
const BOSS_PIECE_SECONDS := 1.0
const SLOW_SPEED := 0.3        # when a boss falls
const SLOW_SECONDS := 0.45
const SLOW_FADE := 0.25

class Piece:
	var picture: Texture2D     # none: a plain block
	var part: Rect2
	var at: Vector2
	var velocity: Vector2
	var turn: float
	var spin: float
	var size: Vector2          # scale of the picture
	var age := 0.0
	var life: float

class Spark:
	var at: Vector2
	var velocity: Vector2
	var color: Color
	var age := 0.0

class Light:
	var from: Vector2
	var age := 0.0

class Ray:
	var points: PackedVector2Array

var pieces: Array[Piece] = []
var sparks: Array[Spark] = []
var lights: Array[Light] = []
var _rays: Array[Ray] = []
var _rays_age := 0.0
var _glows := MAX_GLOWS
var _slowed := 1.0             # what it has multiplied the game's speed by
var _slowing: Tween
var _drew := false

@onready var _player: Node2D = get_tree().get_first_node_in_group("player")

func _ready() -> void:
	get_parent().get_node("Enemies").child_entered_tree.connect(_on_enemy_added)

func _exit_tree() -> void:
	_set_slow(1.0)

func _on_enemy_added(enemy: Node) -> void:
	enemy.struck.connect(_on_struck.bind(enemy))
	enemy.died.connect(_on_died.bind(enemy))

func _on_struck(way: Vector2, color: Color, enemy: Node2D) -> void:
	var glow := _glows >= 1.0
	if enemy.flinch(way, glow) and glow:
		_glows -= 1.0
	var edge: Vector2 = enemy.global_position - way * (18.0 + enemy.extra_reach)
	for i in 3:
		if sparks.size() >= MAX_SPARKS:
			return
		var spark := Spark.new()
		spark.at = edge
		spark.velocity = Vector2.ZERO if Settings.reduce_motion else -way * 90.0 + Vector2(randf_range(-110.0, 110.0), randf_range(-110.0, 110.0))
		spark.color = color
		sparks.append(spark)

func _on_died(enemy: Node2D) -> void:
	if enemy.is_boss and enemy.xp_value > 0:
		_boss_falls(enemy)
		return
	fall_apart(enemy)
	if enemy.xp_value > 0 and lights.size() < MAX_LIGHTS and not Settings.reduce_motion:
		var light := Light.new()
		light.from = enemy.global_position
		lights.append(light)

# Cut the enemy's own picture into pieces and let them drop.
func fall_apart(enemy: Node2D, cuts := CUTS, life := PIECE_SECONDS, force := 1.0) -> void:
	var sprite: Sprite2D = enemy.get_node_or_null("Sprite2D")
	var picture: Texture2D = sprite.texture if sprite != null else null
	var whole := picture.get_size() if picture != null else Vector2(28, 26)
	if picture == null:
		cuts = Vector2i(cuts.y, cuts.x)  # a Riemann Sum's bars
	var size: Vector2 = sprite.global_scale if picture != null else enemy.scale
	var turn: float = sprite.global_rotation if picture != null else 0.0
	var cut := whole / Vector2(cuts)
	for y in cuts.y:
		for x in cuts.x:
			if pieces.size() >= MAX_PIECES:
				return
			var piece := Piece.new()
			piece.picture = picture
			piece.part = Rect2(Vector2(x, y) * cut, cut)
			piece.size = size
			piece.turn = turn
			piece.life = life
			var out := ((piece.part.get_center() - whole / 2.0) * size).rotated(turn)
			piece.at = enemy.global_position + out
			if not Settings.reduce_motion:
				piece.velocity = (enemy.struck_way * Vector2(90, 60) + out.normalized() * randf_range(25.0, 60.0) + Vector2(0, -randf_range(40.0, 95.0))) * force
				piece.spin = randf_range(-4.0, 4.0)
			pieces.append(piece)

func _boss_falls(boss: Node2D) -> void:
	pieces.resize(mini(pieces.size(), MAX_PIECES - BOSS_CUTS.x * BOSS_CUTS.y))  # room for all of it
	fall_apart(boss, BOSS_CUTS, BOSS_PIECE_SECONDS, 1.8)
	if Settings.reduce_motion:
		return
	_rays_age = 0.0
	_rays.clear()
	for i in BOSS_LIGHTS:  # out along the board: straight, then a bend of 45 degrees
		var way := Vector2.from_angle(TAU * i / BOSS_LIGHTS)
		var bend := boss.global_position + way * BOSS_LIGHT_LENGTH * randf_range(0.25, 0.5)
		var ray := Ray.new()
		ray.points = [boss.global_position, bend, bend + way.rotated(PI / 4.0 * (1.0 if i % 2 else -1.0)) * BOSS_LIGHT_LENGTH * 0.6]
		_rays.append(ray)
	if _slowing != null:
		_slowing.kill()
	_set_slow(SLOW_SPEED)
	_slowing = create_tween().set_ignore_time_scale().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_slowing.tween_interval(SLOW_SECONDS)
	_slowing.tween_method(_set_slow, SLOW_SPEED, 1.0, SLOW_FADE)

# On top of whatever speed the game is running at.
func _set_slow(speed: float) -> void:
	Engine.time_scale *= speed / _slowed
	_slowed = speed

func _process(delta: float) -> void:
	_glows = minf(_glows + GLOWS_PER_SECOND * delta, MAX_GLOWS)
	for piece in pieces:
		piece.age += delta
		if not Settings.reduce_motion:
			piece.velocity.y += PIECE_FALL * delta
			piece.at += piece.velocity * delta
			piece.turn += piece.spin * delta
	for spark in sparks:
		spark.age += delta
		spark.at += spark.velocity * delta
	var arrived := false
	for light in lights:
		light.age += delta
		arrived = arrived or light.age >= LIGHT_SECONDS
	if arrived:
		_player.get_node("Look").catch_light()
	pieces = pieces.filter(func(p: Piece) -> bool: return p.age < p.life)
	sparks = sparks.filter(func(s: Spark) -> bool: return s.age < SPARK_SECONDS)
	lights = lights.filter(func(l: Light) -> bool: return l.age < LIGHT_SECONDS)
	_rays_age += delta
	if _rays_age >= BOSS_LIGHT_SECONDS:
		_rays.clear()
	var anything := not (pieces.is_empty() and sparks.is_empty() and lights.is_empty() and _rays.is_empty())
	if anything or _drew:  # once more after the last one, to clear it
		queue_redraw()
	_drew = anything

func _draw() -> void:
	var softer := 0.6 if Settings.reduce_flashing else 1.0
	for ray in _rays:
		var t := _rays_age / BOSS_LIGHT_SECONDS
		draw_polyline(ray.points, Color(Look.HOT, 0.45 * (1.0 - t) * softer), 2.5)
		for i in 4:
			_dot(ray.points, t * 1.2 - i * 0.03, 6.0)
	for light in lights:
		var t := light.age / LIGHT_SECONDS
		var path := path_to(light.from, _player.global_position)
		draw_polyline(path, Color(Look.HOT, 0.4 * (1.0 - t) * softer), 2.0)
		for i in 3:
			_dot(path, t * t - i * 0.04, 5.0)
	for piece in pieces:
		var fade := Color(1, 1, 1, 1.0 - piece.age / piece.life)
		draw_set_transform(piece.at, piece.turn, piece.size)
		var box := Rect2(-piece.part.size / 2.0, piece.part.size)
		if piece.picture != null:
			draw_texture_rect_region(piece.picture, box, piece.part, fade)
		else:
			draw_rect(box, Color(Look.INK, fade.a))
			draw_rect(box.grow(-2.0), Color(Look.THREAT, fade.a))
	draw_set_transform(Vector2.ZERO)
	for spark in sparks:
		draw_rect(Rect2(spark.at - Vector2.ONE * 1.5, Vector2.ONE * 3.0), Color(spark.color, 1.0 - spark.age / SPARK_SECONDS))

# Straight, then diagonal, like the copper on the board.
static func path_to(from: Vector2, to: Vector2) -> PackedVector2Array:
	var gap := to - from
	return [from, to - gap.sign() * minf(absf(gap.x), absf(gap.y)), to]

func _dot(path: PackedVector2Array, share: float, size: float) -> void:
	var first := path[0].distance_to(path[1])
	var second := path[1].distance_to(path[2])
	var along := clampf(share, 0.0, 1.0) * (first + second)
	var at := path[0].move_toward(path[1], along) if along <= first else path[1].move_toward(path[2], along - first)
	draw_rect(Rect2(at - Vector2.ONE * size / 2.0, Vector2.ONE * size), Look.HOT)
