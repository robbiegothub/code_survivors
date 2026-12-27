extends Node
class_name WeaponController

signal action_ran(type: StringName, step: int)  # step: its place in its thread, from 1
signal fired(way: Vector2)  # a shot left the player

@export var projectile_scene: PackedScene
@export var fire_interval: float = 1.0
@export var projectile_speed: float = 200.0
@export var projectile_damage: int = 13
@export var projectile_count: int = 1
@export var spread_angle_degrees: float = 15.0  # Angle between projectiles when count > 1

const Look := preload("res://Scripts/look.gd")
const BlockLessons := preload("res://Scripts/block_lessons.gd")
const AoeFlash := preload("res://Scripts/aoe_flash.gd")
const LineFlash := preload("res://Scripts/line_flash.gd")
const HelperBot := preload("res://Scripts/helper_bot.gd")
const BreakpointMine := preload("res://Scripts/breakpoint_mine.gd")

const ACTION_RANGE := 650.0     # about as far as the player can see
const AOE_RADIUS_SCALE := 25.0  # a Damage Area's "radius" number is in these pixel units

const PROJECTION_RANGE := 320.0

const ACTION_TIME := 0.2         # seconds each action after the first adds to the reload

var _timer: float = 0.0
var _reload: float = 0.0         # set by each fire tick from how long its program took
var _player: Node2D
var _projectiles_container: Node2D
var _program: WeaponProgram
var _interpreter: BlockInterpreter

const MAX_EVENTS_PER_TICK := 64  # cap so an on_kill -> AoE -> on_kill cascade can't hang the frame

# Per-event scratch state, reset at the start of every event run.
var _shots_at: Dictionary = {}  # target -> shots fired at it this run; drives the spread fan
var _damage_mult: float = 1.0  # boost_damage stacks into this
var _shot_scale: float = 1.0   # scale blocks set this: size and speed of later shots
var _pierce: int = 0           # pierce blocks set this; shots consume it

var _hit_color := Color.WHITE  # of the running action's subject, for the sparks when it hits

# These last for the whole run, not just one event.
var variable: float = 0.0      # the player's x
var _training: float = 0.0     # 0 = untrained, 1 = fully trained (double damage)
var _damage_added_up := 0      # the player's damage_done when Integral last let it out
var _crowd_log: Array[int] = []  # how many enemies there were, every CROWD_LOG_SECONDS
var _crowd_log_in := 0.0
const CROWD_LOG_SECONDS := 0.5
const CROWD_LOG_SIZE := 6      # so the oldest is from 3 seconds ago
const INTEGRAL_SHARE := 0.1
const INTEGRAL_MOST := 4.0     # times a normal shot's damage
const INTEGRAL_RADIUS := 190.0
const TRAINING_RATE := 0.02    # share of the remaining improvement gained per Train

const CLUSTER_RADIUS := 100.0
const CLUSTER_SAMPLES := 40    # candidate centres to try, so huge crowds stay cheap

# Events are queued and drained sequentially so a kill caused mid-event still fires
# On Kill, without re-entering the interpreter (which would corrupt the in-flight run).
var _running: bool = false
var _event_queue: Array[StringName] = []

func _ready() -> void:
	_player = get_parent()
	# Find the projectiles container in Main. Falls back to current_scene if missing.
	_projectiles_container = get_tree().current_scene.get_node_or_null("Projectiles")
	if _projectiles_container == null:
		_projectiles_container = get_tree().current_scene
	# Build the starting weapon program and the interpreter that runs it.
	# Later this program will come from the player's saved blocks / the editor.
	_program = _build_default_program()
	_interpreter = BlockInterpreter.new(_program, self)
	action_ran.connect(func(type: StringName, _step: int) -> void:
		_hit_color = BlockLessons.TOPICS[BlockLessons.topic_of(type)]["color"])
	# Listen for the events that other hat blocks (on_kill / on_take_damage) run on.
	if _player.has_signal("enemy_killed"):
		_player.connect("enemy_killed", _on_player_killed)
	if _player.has_signal("took_damage"):
		_player.connect("took_damage", _on_player_took_damage)

func _physics_process(delta: float) -> void:
	_log_crowd(delta)
	_timer -= delta
	if _timer <= 0.0:
		execute()
		_timer = _reload

# === The "program" ===
# The weapon's behavior lives in a WeaponProgram (a graph of blocks). Each game event
# runs the chain hanging off that event's hat block.
func execute() -> void:
	_enqueue_event(&"on_fire_tick")

func _on_player_killed() -> void:
	_enqueue_event(&"on_kill")

func _on_player_took_damage() -> void:
	_enqueue_event(&"on_take_damage")

# Queue an event. If nothing is currently running, drain right away; otherwise the
# in-flight drain loop will pick it up once the current event finishes.
func _enqueue_event(event_type: StringName) -> void:
	if _interpreter == null:
		return
	_event_queue.append(event_type)
	if not _running:
		_drain_events()

func _drain_events() -> void:
	_running = true
	var processed := 0
	while not _event_queue.is_empty():
		processed += 1
		if processed > MAX_EVENTS_PER_TICK:
			_event_queue.clear()  # runaway cascade; drop the rest this frame
			break
		var event_type: StringName = _event_queue.pop_front()
		_run_event(event_type)
	_running = false

# Run the program for one event. Resets per-run scratch state and the compute budget.
func _run_event(event_type: StringName) -> void:
	_shots_at.clear()
	_damage_mult = 1.0
	_shot_scale = 1.0
	_pierce = int(BlockCatalog.bonus(&"pipeline"))
	_interpreter.max_loop_depth = BlockCatalog.max_loop_depth()
	_interpreter.max_loop_iterations = BlockCatalog.number_cap
	var actions := _interpreter.run(event_type)
	if event_type == &"on_fire_tick":
		_reload = reload_time(actions)

# Time until the next fire tick, given how many actions the slowest thread did.
func reload_time(actions: int) -> float:
	return (fire_interval + ACTION_TIME * maxi(actions - 1, 0)) * (1.0 - BlockCatalog.bonus(&"caching"))

# The boosts that build up along one thread.
func get_modifiers() -> Array:
	return [_damage_mult, _pierce, _shot_scale]

func set_modifiers(modifiers: Array) -> void:
	_damage_mult = modifiers[0]
	_pierce = modifiers[1]
	_shot_scale = modifiers[2]

# The starting program, hand-built in code. It reproduces the original behavior:
#   on_fire_tick -> shoot_toward( find_nearest_enemy )
# Once the GraphEdit editor exists, it will produce this same structure instead.
func _build_default_program() -> WeaponProgram:
	var prog := WeaponProgram.new()
	# Positions are editor metadata so the nodes don't stack when the editor opens.
	prog.add_node(BlockNode.new(&"hat", &"on_fire_tick", {}, Vector2(60, 60)))
	prog.add_node(BlockNode.new(&"enemy", &"find_nearest_enemy", {}, Vector2(60, 280)))
	prog.add_node(BlockNode.new(&"shoot", &"shoot_toward", {}, Vector2(440, 140)))
	# Execution flow: the hat kicks off the shoot block.
	prog.connect_ports(&"hat", &"next", &"shoot", &"exec")
	# Data flow: the nearest enemy feeds the shoot block's target input.
	prog.connect_ports(&"enemy", &"enemy", &"shoot", &"target")
	return prog

# Read/write access to the running program, used by the block editor.
func get_program() -> WeaponProgram:
	return _program

func set_program(program: WeaponProgram) -> void:
	_program = program
	_interpreter = BlockInterpreter.new(_program, self)

# === Operations (the primitives blocks dispatch to) ===

# Fire at a target. projectile_count shots go out per call. Repeat shots at the same
# target fan out so they don't stack; the first shot at each target flies straight.
func op_shoot_at(target: Node2D) -> void:
	var base_dir := (target.global_position - _player.global_position).normalized()
	for i in maxi(projectile_count, 1) + int(BlockCatalog.bonus(&"sample_size")):
		var index: int = _shots_at.get(target, 0)
		_shots_at[target] = index + 1
		op_shoot_in_direction(base_dir.rotated(deg_to_rad(_spread_offset_deg(index))))

func op_find_nearest_enemy() -> Node2D:
	return nearest_enemy_to(_player.global_position)

func nearest_enemy_to(point: Vector2, ignore := {}) -> Node2D:
	var enemies := get_tree().get_nodes_in_group("enemies")
	var nearest: Node2D = null
	var nearest_dist := INF
	for e in enemies:
		var d: float = point.distance_squared_to(e.global_position)
		if d < nearest_dist and not ignore.has(e):
			nearest_dist = d
			nearest = e
	return nearest

func op_shoot_in_direction(dir: Vector2) -> void:
	spawn_shot(_player.global_position, dir, _current_damage())

func spawn_shot(from: Vector2, dir: Vector2, damage: int) -> Area2D:
	var p: Area2D = projectile_scene.instantiate()
	p.position = from
	p.setup(dir, projectile_speed * _shot_scale, damage)
	p.scale *= _shot_scale
	p.pierce = _pierce
	p.color = _hit_color
	_projectiles_container.add_child(p)
	if from == _player.global_position:
		fired.emit(dir)
	return p

# Symmetric fan offset for the k-th projectile fired at one target this tick: 0, +s, -s, +2s, -2s, ...
func _spread_offset_deg(k: int) -> float:
	var tier := int(ceil(k / 2.0))
	var dir_sign := 1.0 if (k % 2 == 1) else -1.0
	return spread_angle_degrees * float(tier) * dir_sign

# --- Sensors (data blocks read these) ---

func op_enemy_count() -> int:
	return get_tree().get_nodes_in_group("enemies").size()

func op_random_enemy() -> Node2D:
	var enemies := get_tree().get_nodes_in_group("enemies")
	if enemies.is_empty():
		return null
	return enemies[randi() % enemies.size()] as Node2D

func op_player_health_percent() -> float:
	# _player is typed Node2D, so read player-specific members dynamically.
	var cur: Variant = _player.get("current_health")
	var mx: Variant = _player.get("max_health")
	if cur == null or mx == null or float(mx) <= 0.0:
		return 0.0
	return float(cur) / float(mx) * 100.0

func op_closest_enemy_distance() -> float:
	var e := op_find_nearest_enemy()
	if e == null:
		return INF
	return _player.global_position.distance_to(e.global_position)

func op_player_position() -> Vector2:
	return _player.global_position

# Position sensors return null when there's no enemy, so Damage Area does nothing.
func op_enemy_position(enemy: Node2D) -> Variant:
	if enemy == null:
		return null
	return enemy.global_position

func _log_crowd(delta: float) -> void:
	_crowd_log_in -= delta
	if _crowd_log_in <= 0.0:
		_crowd_log_in = CROWD_LOG_SECONDS
		_crowd_log.append(op_enemy_count())
		if _crowd_log.size() > CROWD_LOG_SIZE:
			_crowd_log.pop_front()

func op_rate_of_change() -> int:
	return op_enemy_count() - _crowd_log[0] if not _crowd_log.is_empty() else 0

# How much an enemy lies in the direction the player is moving: 1 ahead, -1 behind.
func op_dot_product(enemy: Node2D) -> float:
	if enemy == null:
		return 0.0
	return _player.facing.dot(_player.global_position.direction_to(enemy.global_position))

func op_enemy_by_health(most: bool) -> Node2D:
	var best: Node2D = null
	for e in get_tree().get_nodes_in_group("enemies"):
		if best == null or (e.current_health > best.current_health if most else e.current_health < best.current_health):
			best = e
	return best

func op_average_distance() -> float:
	var enemies := get_tree().get_nodes_in_group("enemies")
	if enemies.is_empty():
		return INF
	var total := 0.0
	for e in enemies:
		total += _player.global_position.distance_to(e.global_position)
	return total / enemies.size()

func op_average_position() -> Variant:
	return _mean_position(get_tree().get_nodes_in_group("enemies"))

# The enemy farthest from the average position.
func op_outlier_enemy() -> Node2D:
	var center: Variant = op_average_position()
	var outlier: Node2D = null
	var farthest := -1.0
	for e in get_tree().get_nodes_in_group("enemies"):
		var d: float = e.global_position.distance_squared_to(center)
		if d > farthest:
			farthest = d
			outlier = e
	return outlier

# The middle of the group around whichever enemy has the most neighbours.
func op_cluster_center() -> Variant:
	var enemies := get_tree().get_nodes_in_group("enemies")
	var biggest: Array = []
	for candidate in enemies.slice(0, CLUSTER_SAMPLES):
		var group := enemies.filter(func(e: Node2D) -> bool:
			return e.global_position.distance_to(candidate.global_position) <= CLUSTER_RADIUS)
		if group.size() > biggest.size():
			biggest = group
	return _mean_position(biggest)

func _mean_position(enemies: Array) -> Variant:
	if enemies.is_empty():
		return null
	var total := Vector2.ZERO
	for e in enemies:
		total += e.global_position
	return total / enemies.size()

# --- Verbs ---

func op_shoot_k_nearest(k: int) -> void:
	var enemies := get_tree().get_nodes_in_group("enemies")
	var origin := _player.global_position
	enemies.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		return origin.distance_squared_to(a.global_position) < origin.distance_squared_to(b.global_position))
	for e in enemies.slice(0, k):
		op_shoot_at(e)

func op_train() -> void:
	_training += (1.0 - _training) * TRAINING_RATE

func op_set_variable(value: float) -> void:
	if not is_nan(value):
		variable = clampf(value, -BlockInterpreter.MAX_RESULT, BlockInterpreter.MAX_RESULT)

func _current_damage() -> int:
	return _scaled_damage(1.0)

# A share of a normal shot's damage, including boosts, training and upgrades.
func _scaled_damage(share: float) -> int:
	var damage := projectile_damage * _damage_mult * (1.0 + _training) * share
	damage *= 1.0 + BlockCatalog.bonus(&"weights")
	if randf() < BlockCatalog.bonus(&"critical_value"):
		damage *= 2.0
	return maxi(int(damage), 1)

func op_heal_self(amount: int) -> void:
	# Grants a temporary buffer above max HP, so it does something even at full health.
	if _player.has_method("add_overheal"):
		_player.call("add_overheal", amount)
	elif _player.has_method("heal"):
		_player.call("heal", amount)

# Increase this run's outgoing damage (shots and areas) by a percent. Boosts stack.
func op_boost_damage(percent: float) -> void:
	_damage_mult += percent / 100.0

# Make this run's shots pass through extra enemies.
func op_pierce(times: int) -> void:
	_pierce = maxi(_pierce, times + int(BlockCatalog.bonus(&"pipeline")))

# Deal damage to every enemy within `radius_units` (scaled to pixels) of a point.
func op_damage_area(center: Vector2, radius_units: float) -> void:
	var radius := radius_units * AOE_RADIUS_SCALE
	if radius <= 0.0:
		return
	explode(center, radius, _current_damage())

# Damage every enemy within `radius` pixels of a point.
func explode(center: Vector2, radius: float, damage: int, color := _hit_color) -> void:
	for e in enemies_near(center, radius):
		e.hit_by(damage, center.direction_to(e.global_position), color)
	_flash_circle(center, radius)

# Straight from the player.
func _hit(enemy: Node2D, damage: int) -> void:
	enemy.hit_by(damage, _player.global_position.direction_to(enemy.global_position), _hit_color)

func enemies_near(center: Vector2, radius: float) -> Array:
	return get_tree().get_nodes_in_group("enemies").filter(func(e: Node2D) -> bool:
		return center.distance_to(e.global_position) <= radius + e.extra_reach)

func _flash_circle(center: Vector2, radius: float, color := Look.MINT) -> void:
	var flash := AoeFlash.new()
	flash.position = center
	flash.radius = radius
	flash.color = color
	_projectiles_container.add_child(flash)

func _flash_line(points: PackedVector2Array, color: Color, width := 2.5, traced := true) -> void:
	var flash := LineFlash.new()
	flash.points = points
	flash.color = color
	flash.width = width
	flash.traced = traced
	_projectiles_container.add_child(flash)

# --- Actions with no inputs, or just a target ---

func op_broadcast() -> void:
	for i in 8:
		spawn_shot(_player.global_position, Vector2.RIGHT.rotated(TAU * i / 8.0), _scaled_damage(0.5))

func op_linked_list(target: Node2D) -> void:
	var points: PackedVector2Array = [_player.global_position]
	var visited: Array = []
	var current := target
	while current != null and visited.size() < 4:
		visited.append(current)
		points.append(current.global_position)
		var next: Node2D = null
		for e in enemies_near(current.global_position, 180.0):
			if not visited.has(e) and (next == null or current.global_position.distance_squared_to(e.global_position)
					< current.global_position.distance_squared_to(next.global_position)):
				next = e
		current = next
	for e in visited:
		_hit(e, _scaled_damage(0.8))
	_flash_line(points, Color(0.45, 0.75, 1.0))

func op_recursion(target: Node2D) -> void:
	var p := spawn_shot(_player.global_position, _player.global_position.direction_to(target.global_position), _current_damage())
	p.splits = 2

func op_gradient_shot(target: Node2D) -> void:
	var p := spawn_shot(_player.global_position, _player.global_position.direction_to(target.global_position), _scaled_damage(1.5))
	p.homing_target = target
	p.lifetime = 4.0
	p.modulate = Color(0.85, 0.6, 1.0)

func op_bell_curve(target: Node2D) -> void:
	var aim := _player.global_position.direction_to(target.global_position)
	for i in 5:
		spawn_shot(_player.global_position, aim.rotated(deg_to_rad(randfn(0.0, 12.0))), _scaled_damage(0.6))

func op_background_bot() -> void:
	_drop(HelperBot, "helper_bots", 3, _scaled_damage(0.6))

func op_breakpoint() -> void:
	_drop(BreakpointMine, "breakpoints", 5, _scaled_damage(3.0))

# Leave something at the player's feet, unless `limit` of them are already out.
func _drop(script: GDScript, group: StringName, limit: int, damage: int) -> void:
	if get_tree().get_nodes_in_group(group).size() >= limit:
		return
	var dropped: Node2D = script.new()
	dropped.weapon = self
	dropped.damage = damage
	dropped.color = _hit_color
	dropped.position = _player.global_position
	dropped.add_to_group(group)
	_projectiles_container.add_child(dropped)

func op_memory_leak(target: Node2D) -> void:
	target.leak(_scaled_damage(2.0))

func op_sleep(target: Node2D) -> void:
	for e in enemies_near(target.global_position, 90.0):
		e.fall_asleep(1.5)
	_flash_circle(target.global_position, 90.0, Color(0.5, 0.7, 1.0))

func op_try_catch() -> void:
	_player.call("raise_shield")

func op_overclock() -> void:
	_player.call("speed_up", 1.4, 2.0)

func op_filter_nearby() -> void:
	for e in enemies_near(_player.global_position, 170.0):
		e.push_by(_player.global_position.direction_to(e.global_position) * 140.0)
		_hit(e, _scaled_damage(0.3))
	_flash_circle(_player.global_position, 170.0, Color(0.45, 0.9, 0.6))

func op_group_by() -> void:
	var center: Variant = op_cluster_center()
	if center == null:
		return
	for e in enemies_near(center, 220.0):
		e.push_by((center - e.global_position).limit_length(90.0))
	_flash_circle(center, 220.0, Color(0.45, 0.9, 0.6))

func op_top_three() -> void:
	var enemies := enemies_near(_player.global_position, ACTION_RANGE)
	enemies.sort_custom(func(a: Node2D, b: Node2D) -> bool: return a.current_health > b.current_health)
	for e in enemies.slice(0, 3):
		_flash_line([_player.global_position, e.global_position], Color(0.45, 0.9, 0.6))
		_hit(e, _scaled_damage(1.2))

func op_sort() -> void:
	var enemies := enemies_near(_player.global_position, ACTION_RANGE)
	enemies.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		return _player.global_position.distance_squared_to(a.global_position) < _player.global_position.distance_squared_to(b.global_position))
	enemies = enemies.slice(0, 5)
	enemies.sort_custom(func(a: Node2D, b: Node2D) -> bool: return a.current_health < b.current_health)
	for i in enemies.size():
		_flash_line([_player.global_position, enemies[i].global_position], Color(1.0, 0.6, 0.35), 2.0 + i)
		_hit(enemies[i], _scaled_damage(0.6 + 0.3 * i))

func op_binary_search() -> void:
	var strongest: Node2D = null
	for e in enemies_near(_player.global_position, ACTION_RANGE):
		if strongest == null or e.current_health > strongest.current_health:
			strongest = e
	if strongest == null:
		return
	_flash_circle(strongest.global_position, 40.0, Color(1.0, 0.6, 0.35))
	var hit := _scaled_damage(1.5)
	_hit(strongest, hit if strongest.is_boss else maxi(hit, ceili(strongest.current_health / 2.0)))

func op_hash_table(target: Node2D) -> void:
	_flash_line([_player.global_position, target.global_position], Color(1.0, 0.6, 0.35))
	_hit(target, _scaled_damage(1.3))

# Dijkstra's algorithm, from the player to the farthest enemy nearby. Using the square of
# each distance makes several short hops cheaper than one long one, so it goes through
# the crowd instead of straight across.
func op_shortest_path() -> void:
	var enemies := enemies_near(_player.global_position, ACTION_RANGE)
	if enemies.is_empty():
		return
	enemies.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		return _player.global_position.distance_squared_to(a.global_position) < _player.global_position.distance_squared_to(b.global_position))
	enemies = enemies.slice(0, 40)  # plenty, and it keeps big crowds quick
	var cost: Array[float] = []
	var previous: Array[int] = []
	for e in enemies:
		cost.append(_player.global_position.distance_squared_to(e.global_position))
		previous.append(-1)
	var open := range(enemies.size())
	while not open.is_empty():
		var current: int = open[0]
		for i in open:
			if cost[i] < cost[current]:
				current = i
		open.erase(current)
		for i in open:
			var through: float = cost[current] + enemies[current].global_position.distance_squared_to(enemies[i].global_position)
			if through < cost[i]:
				cost[i] = through
				previous[i] = current
	var points: PackedVector2Array = []
	var step := enemies.size() - 1
	while step >= 0:
		points.append(enemies[step].global_position)
		_hit(enemies[step], _scaled_damage(0.8))
		step = previous[step]
	points.append(_player.global_position)
	_flash_line(points, Color(1.0, 0.6, 0.35))

# Slide enemies straight onto the line through the player and the target.
func op_projection(target: Node2D) -> void:
	var from := _player.global_position
	var along := from.direction_to(target.global_position)
	for e in enemies_near(from, PROJECTION_RANGE):
		var offset: Vector2 = e.global_position - from
		e.push_by((along * offset.dot(along) - offset).limit_length(150.0))
		_hit(e, _scaled_damage(0.7))
	_flash_line([from - along * PROJECTION_RANGE, from + along * PROJECTION_RANGE], Color(0.89, 0.82, 0.63), 2.5, false)

func op_transform() -> void:
	for shot in _projectiles_container.get_children():
		if shot is Area2D and not shot.is_queued_for_deletion():
			var nearest := nearest_enemy_to(shot.global_position, shot._hit)
			if nearest != null:
				shot.homing_target = null
				shot.setup(shot.global_position.direction_to(nearest.global_position), shot.speed, shot.damage)

func op_scale() -> void:
	_shot_scale = 2.0

# The blast's own damage doesn't count towards the next one, or it would feed itself.
func op_integral() -> void:
	var damage := roundi((_player.damage_done - _damage_added_up) * INTEGRAL_SHARE)
	if damage > 0:
		explode(_player.global_position, INTEGRAL_RADIUS, mini(damage, _scaled_damage(INTEGRAL_MOST)))
	_damage_added_up = _player.damage_done

# The aim starts off well to the side, and each shot is off by half as much, on the other side.
func op_taylor_series(target: Node2D) -> void:
	var aim := _player.global_position.direction_to(target.global_position)
	var error := 0.7
	for i in 5:
		spawn_shot(_player.global_position, aim.rotated(error if i < 4 else 0.0), _scaled_damage(0.5 + 0.25 * i))
		error *= -0.5

func op_limit() -> void:
	_player.approach_limit(2.0)

func op_monte_carlo() -> void:
	for i in 6:
		var offset := Vector2.RIGHT.rotated(randf() * TAU) * sqrt(randf()) * 250.0  # even over the circle
		explode(_player.global_position + offset, 60.0, _scaled_damage(0.8))

func op_prune() -> void:
	for e in enemies_near(_player.global_position, ACTION_RANGE):
		if not e.is_boss and e.current_health < e.max_health * 0.3:
			_flash_circle(e.global_position, 24.0, Color(0.85, 0.6, 1.0))
			_hit(e, e.current_health)

# Beam along the line that best fits the enemies, measuring each one's distance straight
# to the line so that steep lines work too.
func op_regression_line() -> void:
	var enemies := enemies_near(_player.global_position, ACTION_RANGE)
	if enemies.is_empty():
		return
	var center: Vector2 = _mean_position(enemies)
	var along := _player.global_position.direction_to(center)  # one enemy: aim at it
	if enemies.size() > 1:
		var xx := 0.0
		var yy := 0.0
		var xy := 0.0
		for e in enemies:
			var d: Vector2 = e.global_position - center
			xx += d.x * d.x
			yy += d.y * d.y
			xy += d.x * d.y
		along = Vector2.from_angle(0.5 * atan2(2.0 * xy, xx - yy))
	for e in enemies:
		if absf(along.cross(e.global_position - center)) <= 35.0:
			_hit(e, _current_damage())
	_flash_line([center - along * ACTION_RANGE, center + along * ACTION_RANGE], Color(0.85, 0.6, 1.0), 6.0, false)
