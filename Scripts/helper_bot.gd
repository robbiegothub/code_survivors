extends Node2D

# Dropped by the Background Bot action: shoots the nearest enemy by itself for a while.

const LIFETIME := 8.0
const FIRE_INTERVAL := 0.8

var weapon: WeaponController
var damage := 1
var _life := LIFETIME
var _timer := 0.0

func _physics_process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = FIRE_INTERVAL
		var target := weapon.nearest_enemy_to(global_position)
		if target != null:
			var shot := weapon.spawn_shot(global_position, global_position.direction_to(target.global_position), damage)
			shot.pierce = int(BlockCatalog.bonus(&"pipeline"))  # not the program's own Pierce

func _draw() -> void:
	draw_rect(Rect2(-14, -12, 28, 24), Color(0.15, 0.2, 0.3))
	draw_rect(Rect2(-11, -9, 22, 18), Color(0.45, 0.75, 1.0))
	draw_rect(Rect2(-7, -4, 4, 6), Color(0.1, 0.1, 0.15))
	draw_rect(Rect2(3, -4, 4, 6), Color(0.1, 0.1, 0.15))
