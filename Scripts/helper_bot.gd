extends Node2D

# Dropped by the Background Bot action: shoots the nearest enemy by itself for a while.

const Look := preload("res://Scripts/look.gd")
const ART := preload("res://Assets/art/helper_bot.svg")
const LIFETIME := 8.0
const FIRE_INTERVAL := 0.8

var weapon: WeaponController
var damage := 1
var color: Color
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
			shot.color = color

func _draw() -> void:
	Look.draw_art(self, ART)
