extends "res://Scripts/enemy.gd"

# Looks at how fast the player is moving, which is the derivative of where they are, to work
# out where they'll be, and cuts them off there. Changing direction throws it off.

signal acted(what: String)  # aim

const Art := preload("res://Scripts/calculus_art.gd")
const AIM_SECONDS := 1.3
const MAX_LEAD := 1.6      # seconds ahead it dares to guess
const ARRIVED := 24.0

var spot := Vector2.ZERO   # where it's heading
var _aim_in := 0.0
var _mark := Node2D.new()  # over the crowd

func _ready() -> void:
	super()
	_mark.z_index = 1
	_mark.draw.connect(_draw_mark)
	add_child(_mark)

func _physics_process(delta: float) -> void:
	if _player != null and _sleep_time <= 0.0:
		_aim_in -= delta
		if _aim_in <= 0.0:
			_aim()
	super(delta)
	queue_redraw()
	_mark.queue_redraw()

func _aim() -> void:
	_aim_in = AIM_SECONDS
	var lead := minf(global_position.distance_to(_player.global_position) / speed, MAX_LEAD)
	spot = _player.global_position + _player.velocity * lead
	acted.emit("aim")

func _wanted_velocity(direction: Vector2) -> Vector2:
	if global_position.distance_to(spot) < ARRIVED:
		return direction * speed
	return global_position.direction_to(spot) * speed

func _draw() -> void:
	Art.draw_rail(self, velocity.normalized() if velocity.length() > 1.0 else Vector2.RIGHT)

# Where it will cut the player off. Not needed when it's coming straight for them.
func _draw_mark() -> void:
	if _player == null or is_asleep() or global_position.distance_to(spot) < 45.0 or spot.distance_to(_player.global_position) < 60.0:
		return
	Art.draw_forecast(_mark, to_local(_player.global_position), to_local(spot), clampf(global_position.distance_to(spot) / 400.0, 0.0, 1.0))
