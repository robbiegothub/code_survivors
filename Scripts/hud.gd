extends Control

const Look := preload("res://Scripts/look.gd")
const CurveGraph := preload("res://Scripts/curve_graph.gd")
const BARS_GAP := 36.0  # from the player's centre down to the bars; clears the sprite

@onready var bars: Control = $BarsContainer
@onready var health_bar: ProgressBar = $BarsContainer/HealthBar
@onready var xp_bar: ProgressBar = $BarsContainer/XPBar
@onready var level_label: Label = $BarsContainer/LevelLabel
@onready var kill_counter: Label = $KillCounter
@onready var timer: Label = $Timer
@onready var goal: Label = $Goal
@onready var boss_bar: Control = $BossBar
@onready var banner: Control = $Banner

const BANNER_SECONDS := 4.0

@onready var curve: Control = _add_curve()

# What's under the timer, which moves down to make room when text is larger.
@onready var _tops := { curve: curve.offset_top, goal: goal.offset_top, boss_bar: boss_bar.offset_top, banner: banner.offset_top }

var _player: Node2D
var _boss: Node2D
var _banner_left := 0.0

func _init() -> void:
	# Keep the bars on the player if the window is resized while paused.
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	Settings.changed.connect(_make_room_for_text)
	_make_room_for_text()
	# Find the player in the scene tree and connect to its signals.
	# We use a group so the HUD doesn't need to know exactly where the player lives.
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		push_error("HUD couldn't find a player node in the 'player' group!")
		return
	_player = player
	
	health_bar.draw.connect(_draw_health_cells)
	player.health_changed.connect(_on_health_changed)
	player.xp_changed.connect(_on_xp_changed)
	player.leveled_up.connect(_on_leveled_up)
	player.kills_changed.connect(_on_kills_changed)


func _add_curve() -> Control:
	var made := CurveGraph.new()
	add_child(made)
	move_child(made, 0)  # messages go over it
	made.set_anchors_preset(PRESET_CENTER_TOP)
	made.offset_left = -CurveGraph.SIZE.x / 2.0
	made.offset_top = 77.0
	made.offset_right = CurveGraph.SIZE.x / 2.0
	return made

func _make_room_for_text() -> void:
	for control in _tops:
		control.offset_top = _tops[control] * Settings.text_scale()
	curve.offset_bottom = curve.offset_top + CurveGraph.SIZE.y

# Hang the bars under wherever the player is drawn, whatever the window size or camera.
func _process(delta: float) -> void:
	# Stops with the game, so opening the editor doesn't use the message up.
	if not get_tree().paused:
		_banner_left -= delta
		banner.visible = _banner_left > 0.0
	if _player == null:
		return
	var player_pos := _player.get_global_transform_with_canvas().origin
	if boss_bar.visible:
		var alive: bool = is_instance_valid(_boss) and _boss.current_health > 0
		boss_bar.get_node("Health").value = _boss.current_health if alive else 0
		boss_bar.get_node("Status").text = _boss.status_text() if alive else ""
	bars.position = (player_pos + Vector2(-bars.size.x * bars.scale.x / 2.0, BARS_GAP)).round()

# Ten cells, so health reads at a glance without a number.
func _draw_health_cells() -> void:
	for i in range(1, 10):
		health_bar.draw_rect(Rect2(health_bar.size.x * i / 10.0 - 1.0, 0.0, 2.0, health_bar.size.y), Look.INK)

func _on_health_changed(current: int, max_hp: int) -> void:
	health_bar.max_value = max_hp
	health_bar.value = current

func _on_xp_changed(current: int, needed: int) -> void:
	xp_bar.max_value = needed
	xp_bar.value = current

func _on_leveled_up(new_level: int) -> void:
	level_label.text = "Level %d" % new_level
func _on_kills_changed(total: int) -> void:
	kill_counter.text = "Kills: %d" % total

func show_time(seconds: float) -> void:
	timer.text = "%02d:%02d" % [int(seconds) / 60, int(seconds) % 60]

func show_goal(text: String) -> void:
	goal.text = text

# Red for a threat, unless told otherwise.
func show_banner(title: String, hint: String, color := Color(1.0, 0.549, 0.604, 1)) -> void:
	banner.get_node("Title").text = title
	banner.get_node("Title").add_theme_color_override("font_color", color)
	banner.get_node("Hint").text = hint
	banner.visible = true
	_banner_left = BANNER_SECONDS

func hide_boss() -> void:
	_boss = null
	boss_bar.visible = false

func show_boss(boss: Node2D, boss_name: String) -> void:
	_boss = boss
	boss_bar.get_node("Name").text = boss_name
	boss_bar.get_node("Health").max_value = boss.max_health
	boss_bar.visible = true
