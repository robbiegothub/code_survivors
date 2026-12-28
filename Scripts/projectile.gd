extends Area2D

var direction: Vector2 = Vector2.RIGHT
var speed: float = 400.0
var damage: int = 10
var lifetime: float = 2.0
var pierce: int = 0          # how many extra enemies this shot passes through
var splits: int = 0          # how many more times this shot splits in two when it hits
var color := Color.WHITE     # of the sparks when it hits
var homing_target: Node2D    # if set, the shot keeps turning towards it
var _hit: Dictionary = {}    # enemies already damaged, so a piercing shot can't double-hit one

const TURN_SPEED := 6.0      # radians per second
const SPLIT_ANGLE := 0.6

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func setup(dir: Vector2, spd: float, dmg: int) -> void:
	direction = dir.normalized()
	speed = spd
	damage = dmg
	rotation = direction.angle()  # rotate sprite to face travel direction

func _physics_process(delta: float) -> void:
	if is_instance_valid(homing_target) and homing_target.is_in_group("enemies"):
		var wanted := direction.angle_to(homing_target.global_position - global_position)
		direction = direction.rotated(clampf(wanted, -TURN_SPEED * delta, TURN_SPEED * delta))
		rotation = direction.angle()
	global_position += direction * speed * delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("enemies") and body.has_method("take_damage"):
		if _hit.has(body):
			return  # already pierced this one
		_hit[body] = true
		if body.blocks_shot(direction):
			queue_free()
			return
		body.hit_by(damage, direction, color)
		if splits > 0:
			_split()
		if pierce > 0:
			pierce -= 1  # pass through; keep flying
		else:
			queue_free()

# Two smaller shots carry on past the enemy that was hit.
func _split() -> void:
	for side in [-1.0, 1.0]:
		var child: Area2D = load(scene_file_path).instantiate()
		child.position = position
		child.setup(direction.rotated(SPLIT_ANGLE * side), speed, maxi(damage / 2, 1))
		child.splits = splits - 1
		child.color = color
		child._hit = _hit.duplicate()
		child.scale = scale * 0.8
		get_parent().add_child.call_deferred(child)  # physics is mid-step here
