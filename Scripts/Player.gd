extends CharacterBody2D

const Look := preload("res://Scripts/look.gd")

signal health_changed(current: int, max: int)
signal xp_changed(current: int, needed: int)
signal leveled_up(new_level: int)
signal kills_changed(total: int)
signal enemy_killed       # fired when the player gets a kill (drives on_kill hats)
signal died
signal took_damage        # fired when the player actually loses HP (drives on_take_damage hats)
signal shield_changed(up: bool)


@export var speed: float = 300.0
@export var max_health: int = 100
@export var xp_to_first_level: int = 10
@export var xp_step_per_level: int = 10  # each level needs this much more XP than the last

var current_health: int
var current_xp: int = 0
var current_level: int = 1
var xp_needed: int
var _regen_accumulator: float = 0.0
var kill_count: int = 0


@export var health_regen_percent_per_sec: float = 2.0  # 2% of max HP per second

# Overheal: heal_self can push health above max_health as a temporary buffer that
# decays back down. Capped so repeated healing can't snowball into invincibility.
@export var overheal_cap_multiplier: float = 2.0          # max overheal = max_health * this
@export var overheal_decay_percent_per_sec: float = 5.0   # % of max HP lost per second while above max
var _overheal_accumulator: float = 0.0

const SHIELD_RECHARGE := 5.0
var has_shield := false          # blocks the next hit
var _shield_wait := 0.0          # seconds until another shield can be raised
var facing := Vector2.RIGHT      # the direction last moved in
var _speed_multiplier := 1.0
var _speed_time := 0.0
const GET_GOING := 0.09          # seconds to reach full speed, and to stop
var _walking := Vector2.ZERO     # catches up with the keys; not slowed by what it bumps into

var damage_done := 0             # to enemies, this run
var _limit_left := 0.0           # seconds that enemies near the player are slowed down
const LIMIT_RANGE := 260.0
const LIMIT_SLOWEST := 0.5       # share of their speed right next to the player

var _dead: bool = false  # set once by die(); nothing changes the run's stats after that






func register_kill() -> void:
	if _dead:
		return
	kill_count += 1
	kills_changed.emit(kill_count)
	enemy_killed.emit()


func _ready() -> void:
	current_health = max_health
	xp_needed = xp_to_first_level
	BlockCatalog.upgraded.connect(_on_upgraded)
	# Emit initial values so the UI shows correct numbers on game start
	health_changed.emit(current_health, max_health)
	xp_changed.emit(current_xp, xp_needed)
	leveled_up.emit(current_level)
	kills_changed.emit(kill_count)


func _physics_process(delta: float) -> void:
	var input_vector := Vector2.ZERO
	input_vector.x = Input.get_axis("move_left", "move_right")
	input_vector.y = Input.get_axis("move_up", "move_down")
	input_vector = input_vector.normalized()
	
	_speed_time = maxf(_speed_time - delta, 0.0)
	_shield_wait = maxf(_shield_wait - delta, 0.0)
	if _limit_left > 0.0:
		_limit_left -= delta
		queue_redraw()
	if input_vector != Vector2.ZERO:
		facing = input_vector
	_walking = _walking.move_toward(input_vector * current_speed(), current_speed() / GET_GOING * delta)
	velocity = _walking
	move_and_slide()

	_process_regen(delta)
	_process_overheal(delta)

func take_damage(amount: int) -> void:
	if amount <= 0 or _dead:
		return
	if has_shield:
		has_shield = false
		_shield_wait = SHIELD_RECHARGE
		shield_changed.emit(false)
		queue_redraw()
		return
	amount = maxi(roundi(amount * (1.0 - BlockCatalog.bonus(&"regularization"))), 1)
	current_health = maxi(0, current_health - amount)
	health_changed.emit(current_health, max_health)
	# Run on_take_damage hats now; an emergency heal can still save us this frame.
	took_damage.emit()
	if current_health <= 0:
		die()

func current_speed() -> float:
	return speed * (1.0 + BlockCatalog.bonus(&"bandwidth")) * (_speed_multiplier if _speed_time > 0.0 else 1.0)

func speed_up(multiplier: float, seconds: float) -> void:
	_speed_multiplier = multiplier
	_speed_time = seconds

func approach_limit(seconds: float) -> void:
	_limit_left = seconds

# The share of its speed an enemy at this distance keeps.
func slowdown(distance: float) -> float:
	return lerpf(LIMIT_SLOWEST, 1.0, clampf(distance / LIMIT_RANGE, 0.0, 1.0)) if _limit_left > 0.0 else 1.0

func raise_shield() -> void:
	if not has_shield and _shield_wait <= 0.0:
		has_shield = true
		shield_changed.emit(true)
		queue_redraw()

func _draw() -> void:
	if _limit_left > 0.0:  # rings that halve, and never get to the middle
		for i in 4:
			draw_arc(Vector2.ZERO, LIMIT_RANGE / scale.x * pow(0.5, i), 0.0, TAU, 48, Color(Look.MINT, 0.35 * minf(_limit_left * 2.0, 1.0)), 0.8, true)
	if has_shield:
		for i in 6:
			var from := TAU * i / 6.0 + 0.1
			draw_arc(Vector2.ZERO, 22.0, from, from + TAU / 6.0 - 0.2, 12, Look.MINT, 1.2, true)

func _on_upgraded(id: StringName) -> void:
	if id == &"more_ram" and not _dead:
		var extra := int(BlockCatalog.Upgrades.ALL[id]["step"])
		max_health += extra
		current_health += extra
		health_changed.emit(current_health, max_health)

func heal(amount: int) -> void:
	if _dead:
		return
	current_health = mini(max_health, current_health + amount)
	health_changed.emit(current_health, max_health)

# Heal that can exceed max_health (temporary buffer), up to the overheal cap.
func add_overheal(amount: int) -> void:
	if _dead:
		return
	var cap := int(max_health * overheal_cap_multiplier)
	current_health = mini(cap, current_health + amount)
	health_changed.emit(current_health, max_health)

func gain_xp(amount: int) -> void:
	if _dead:
		return
	current_xp += roundi(amount * (1.0 + BlockCatalog.bonus(&"learning_rate")))
	while current_xp >= xp_needed:
		current_xp -= xp_needed
		level_up()
	xp_changed.emit(current_xp, xp_needed)

# For runs that start at a later stage.
func start_at_level(level: int) -> void:
	current_level = level
	xp_needed = xp_to_first_level + (level - 1) * xp_step_per_level
	leveled_up.emit(level)
	xp_changed.emit(current_xp, xp_needed)

func level_up() -> void:
	current_level += 1
	xp_needed += xp_step_per_level
	leveled_up.emit(current_level)

func die() -> void:
	if _dead:
		return
	_dead = true
	died.emit()

func _process_regen(delta: float) -> void:
	if current_health >= max_health or current_health <= 0:
		return  # Don't regen if already full, or dead
	
	# Calculate fractional HP gained this frame, accumulate until we have a whole HP
	var regen_percent := health_regen_percent_per_sec + BlockCatalog.bonus(&"data_cleaning")
	var hp_per_sec := max_health * (regen_percent / 100.0)
	_regen_accumulator += hp_per_sec * delta
	
	if _regen_accumulator >= 1.0:
		var whole_hp := int(_regen_accumulator)
		_regen_accumulator -= whole_hp
		heal(whole_hp)

func _process_overheal(delta: float) -> void:
	# Bleed any health above max_health back down over time.
	if current_health <= max_health:
		_overheal_accumulator = 0.0
		return

	var loss_per_sec := max_health * (overheal_decay_percent_per_sec / 100.0)
	_overheal_accumulator += loss_per_sec * delta

	if _overheal_accumulator >= 1.0:
		var whole_hp := int(_overheal_accumulator)
		_overheal_accumulator -= whole_hp
		current_health = maxi(max_health, current_health - whole_hp)
		health_changed.emit(current_health, max_health)
