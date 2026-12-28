extends CharacterBody2D

signal died
signal struck(way: Vector2, color: Color)  # an attack got through; `way` is where it was going

@export var speed: float = 101.0
@export var max_health: int = 32.5
@export var contact_damage: int = 10
@export var damage_cooldown: float = 0.5  # Seconds between contact damage ticks
@export var xp_value: int = 4

var current_health: int
var _player: Node2D
var _damage_timer: float = 0.0
var _dead: bool = false
var is_boss := false           # can't be frozen, pushed around or pruned
var _doubled := false
var extra_reach := 0.0         # how much further its edge is from its centre than usual

# Effects from the player's actions.
const PUSH_FRICTION := 900.0
const LEAK_TICK := 0.5
const LEAK_TICKS := 10
var _push := Vector2.ZERO      # extra velocity that fades out
var _sleep_time := 0.0
var _leak_left := 0            # damage still to come from Memory Leak
var _leak_per_tick := 0
var _leak_timer := 0.0

# How it reacts to a hit. Only drawn: it never really moves.
const FLINCH_SECONDS := 0.13
const GLOW_GAP := 0.35         # at most about three times a second, however often it's hit
const JOLT := 5.0              # pixels
var struck_way := Vector2.ZERO
var _flinch := 0.0             # 1 when just hit, fading to 0
var _glow := 0.0
var _next_glow := 0.0

func _ready() -> void:
	current_health = max_health
	# Cache a reference to the player so we don't search for them every frame
	_player = get_tree().get_first_node_in_group("player")

func _physics_process(delta: float) -> void:
	if _player == null:
		return
	
	# Move toward the player
	var direction := (_player.global_position - global_position).normalized()
	velocity = _push if _sleep_time > 0.0 else _wanted_velocity(direction) * _slowdown() + _push
	move_and_slide()
	_process_effects(delta)
	if _dead or _sleep_time > 0.0:
		return
	
	# Tick down damage cooldown
	if _damage_timer > 0.0:
		_damage_timer -= delta
	
	# Check if we're touching the player and can damage them
	if _damage_timer <= 0.0:
		for i in get_slide_collision_count():
			var collision := get_slide_collision(i)
			var collider := collision.get_collider()
			if collider != null and collider.is_in_group("player"):
				collider.take_damage(contact_damage)
				_damage_timer = damage_cooldown
				break

func _wanted_velocity(direction: Vector2) -> Vector2:
	return direction * speed

func _slowdown() -> float:
	return 1.0 if is_boss else _player.slowdown(global_position.distance_to(_player.global_position))

# Shown under a boss's health bar.
func status_text() -> String:
	return ""

# Whether a shot flying in this direction bounces off.
func blocks_shot(_direction: Vector2) -> bool:
	return false

func take_damage(amount: int) -> void:
	if _dead:
		return
	if _player != null:
		_player.damage_done += clampi(amount, 0, current_health)
	current_health -= amount
	if current_health <= 0:
		die()

# An attack from the player, going this way. The color is that of the block behind it.
func hit_by(amount: int, way: Vector2, color: Color) -> void:
	struck_way = way
	var before := current_health
	take_damage(amount)
	if current_health < before:
		struck.emit(way, color)

# Returns whether it brightens too.
func flinch(way: Vector2, may_glow: bool) -> bool:
	struck_way = way
	_flinch = 1.0
	if not may_glow or _next_glow > 0.0:
		return false
	_glow = 1.0
	_next_glow = GLOW_GAP
	return true

# Smaller on a boss, which gets hit all the time.
func flinch_squash() -> Vector2:
	var much := 0.0 if Settings.reduce_motion else _flinch / scale.x
	return Vector2(1.0 + 0.16 * much, 1.0 - 0.15 * much)

func flinch_offset() -> Vector2:
	return Vector2.ZERO if Settings.reduce_motion else struck_way * JOLT * _flinch / scale.x

# Call before adding it to the scene.
func make_boss(health: int, size: float) -> void:
	is_boss = true
	max_health = health
	extra_reach = 15.0 * (size - 1.0)
	scale *= size

# Twice as tough, bigger, and worth twice as much. Works once; returns whether it did.
func double_up() -> bool:
	if is_boss or _doubled or _dead:
		return false
	_doubled = true
	max_health *= 2
	current_health *= 2
	xp_value *= 2
	scale *= 1.35
	extra_reach += 5.0
	return true

func die() -> void:
	# queue_free only takes effect at the end of the frame. Until then, make sure this
	# enemy can't be killed (and rewarded) again or be picked up by sensors and areas.
	_dead = true
	remove_from_group("enemies")
	if _player != null:
		if _player.has_method("gain_xp"):
			_player.gain_xp(xp_value)
		if _player.has_method("register_kill"):
			_player.register_kill()
	queue_free()
	died.emit()

func _process_effects(delta: float) -> void:
	_push = _push.move_toward(Vector2.ZERO, PUSH_FRICTION * delta)
	_sleep_time = maxf(_sleep_time - delta, 0.0)
	if _leak_left > 0:
		_leak_timer -= delta
		if _leak_timer <= 0.0:
			_leak_timer = LEAK_TICK
			var amount := mini(_leak_per_tick, _leak_left)
			_leak_left -= amount
			take_damage(amount)
	if _sleep_time > 0.0:
		modulate = Color(0.62, 0.95, 1.7)
	elif _leak_left > 0:
		modulate = Color(0.72, 1.45, 1.1)
	else:
		modulate = Color.WHITE
	_flinch = maxf(_flinch - delta / FLINCH_SECONDS, 0.0)
	_glow = maxf(_glow - delta / FLINCH_SECONDS, 0.0)
	_next_glow = maxf(_next_glow - delta, 0.0)
	if _glow > 0.0:
		var light := lerpf(1.0, 0.65 if Settings.reduce_flashing else 1.9, _glow)
		modulate *= Color(light, light, light)

# Slide by roughly `offset` pixels, slowing to a stop.
func push_by(offset: Vector2) -> void:
	if is_boss:
		return
	_push = offset.normalized() * sqrt(2.0 * PUSH_FRICTION * offset.length())

func fall_asleep(seconds: float) -> void:
	if is_boss:
		return
	_sleep_time = maxf(_sleep_time, seconds)

func is_asleep() -> bool:
	return _sleep_time > 0.0

func is_leaking() -> bool:
	return _leak_left > 0

# Take `damage` spread over the next few seconds. Repeat leaks add up.
func leak(damage: int) -> void:
	_leak_left += damage
	_leak_per_tick = ceili(_leak_left / float(LEAK_TICKS))
