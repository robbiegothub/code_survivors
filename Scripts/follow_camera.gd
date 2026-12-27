extends Camera2D

# Trails a little behind the player and settles when they stop. Gives one small shake when
# they're hurt. With reduced motion it's locked to the player and never shakes.

const CATCH_UP := 9.0          # how quickly it closes the gap, per second
const MAX_TRAIL := 40.0        # so a very fast player still sees where they're going
const SHAKE_PIXELS := 2.7
const SHAKE_SECONDS := 0.14
const SHAKE_GAP := 0.5         # standing in a crowd isn't one long shake

var _behind := Vector2.ZERO    # from the player to where it's looking
var _last := Vector2.ZERO
var _shake_left := 0.0
var _next_shake := 0.0

@onready var _player: Node2D = get_parent()

func _ready() -> void:
	_last = _player.global_position
	_player.took_damage.connect(_on_took_damage)

func _physics_process(delta: float) -> void:
	var moved := _player.global_position - _last
	_last = _player.global_position
	_shake_left = maxf(_shake_left - delta, 0.0)
	_next_shake = maxf(_next_shake - delta, 0.0)
	if Settings.reduce_motion:
		_behind = Vector2.ZERO
		offset = Vector2.ZERO
		return
	_behind = ((_behind - moved) * exp(-CATCH_UP * delta)).limit_length(MAX_TRAIL)
	var time := Time.get_ticks_msec() / 1000.0
	var strength := SHAKE_PIXELS * pow(_shake_left / SHAKE_SECONDS, 2.0)
	offset = _behind + Vector2(sin(time * 61.0), sin(time * 47.0 + 2.0)) * strength

func _on_took_damage() -> void:
	if _next_shake <= 0.0:
		_shake_left = SHAKE_SECONDS
		_next_shake = SHAKE_GAP
