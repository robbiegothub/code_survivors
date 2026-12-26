extends Node

# Headless regression tests. Run from the project folder with:
#   godot --headless --path . res://tests/run_tests.tscn
# The exit code is the number of failed checks.

const MAIN := "res://Scenes/Main.tscn"
const ENEMY := preload("res://Scenes/enemy.tscn")
const LETHAL := 9999

var main: Node
var player: Node2D
var weapon: WeaponController
var enemies: Node
var projectiles: Node
var level_up: CanvasLayer
var editor: CanvasLayer
var pause_menu: CanvasLayer
var _failures := 0

# 16:9 at several scales, ultrawide, 4:3, tiny and portrait.
const WINDOW_SIZES: Array[Vector2i] = [
	Vector2i(1152, 648), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3440, 1440),
	Vector2i(1024, 768), Vector2i(640, 360), Vector2i(720, 1280),
]

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	# Step out of the current-scene slot so tests can change scenes without freeing us.
	get_tree().current_scene = null
	await _test_kills()
	await _test_level_up_picks()
	await _test_while_cap()
	await _test_overlays()
	await _test_duplicate_event_warning()
	await _test_unapplied_changes()
	await _test_layouts()
	await _test_death()
	print("%d check(s) failed" % _failures)
	get_tree().quit(_failures)

func _check(what: String, actual: Variant, expected: Variant) -> void:
	var ok: bool = actual == expected
	if not ok:
		_failures += 1
	print("%s  %s%s" % ["PASS" if ok else "FAIL", what, "" if ok else " (got %s, expected %s)" % [actual, expected]])

# === Tests ===

func _test_kills() -> void:
	await _fresh_run()
	_spawn(Vector2(200, 0)).take_damage(LETHAL)
	_check("a plain kill counts once", player.kill_count, 1)

	await _fresh_run()
	_use_kill_blast_program()
	_spawn(Vector2(200, 0)).take_damage(LETHAL)
	_check("On Kill -> Damage Area doesn't re-kill the dead enemy", player.kill_count, 1)
	_check("one kill gives one enemy's XP", player.current_xp, 4)

	# The chain reaction the block is meant for still has to work.
	await _fresh_run()
	_use_kill_blast_program()
	var first := _spawn(Vector2(200, 0))
	_spawn(Vector2(210, 0)).current_health = 1
	first.take_damage(LETHAL)
	_check("On Kill -> Damage Area still kills a neighbour", player.kill_count, 2)

func _test_level_up_picks() -> void:
	await _fresh_run()
	for i in 8:  # 8 kills x 4 XP = 32 XP = two levels
		_spawn(Vector2(200, i * 40)).take_damage(LETHAL)
	_check("8 kills in a frame gain two levels", player.current_level, 3)
	var picks := 0
	while level_up.visible and picks < 10:
		level_up._on_choice_pressed(&"repeat")
		picks += 1
	_check("each level gives a pick", picks, 2)
	_check("each pick is granted", BlockCatalog.get_owned(&"repeat"), 2)
	_check("the editor opens after the last pick", editor.visible and get_tree().paused, true)

func _test_while_cap() -> void:
	await _fresh_run()
	_spawn(Vector2(200, 0))
	_spawn(Vector2(-200, 0))
	_use_program({
		&"hat": &"on_fire_tick", &"loop": &"while", &"gt": &"greater_than", &"count": &"enemy_count",
		&"one": &"number", &"shoot": &"shoot_toward", &"near": &"find_nearest_enemy",
	}, [
		[&"hat", &"next", &"loop", &"exec"], [&"gt", &"result", &"loop", &"cond"],
		[&"count", &"count", &"gt", &"a"], [&"one", &"value", &"gt", &"b"],
		[&"loop", &"body", &"shoot", &"exec"], [&"near", &"enemy", &"shoot", &"target"],
	])
	weapon.execute()
	_check("While stops at the Number cap", projectiles.get_child_count(), BlockCatalog.number_cap)

func _test_overlays() -> void:
	await _fresh_run()
	await _press(KEY_ESCAPE)
	_check("Esc pauses", pause_menu.visible and get_tree().paused, true)
	await _press(KEY_B)
	_check("B does nothing over the pause menu", editor.visible, false)
	await _press(KEY_ESCAPE)
	_check("Esc resumes", pause_menu.visible or get_tree().paused, false)

	await _press(KEY_B)
	_check("B opens the editor", editor.visible and get_tree().paused, true)
	await _press(KEY_ESCAPE)
	_check("Esc does nothing over the editor", pause_menu.visible, false)
	await _press(KEY_B)
	_check("B closes the editor", editor.visible or get_tree().paused, false)

	await _fresh_run()
	player.gain_xp(10)
	await _press(KEY_B)
	await _press(KEY_B)
	_check("B can't unpause the level-up screen", level_up.visible and get_tree().paused, true)

func _test_duplicate_event_warning() -> void:
	await _fresh_run()
	BlockCatalog.apply_grant(&"on_kill")
	BlockCatalog.apply_grant(&"on_kill")
	editor.open()
	editor._add_block(&"on_kill")
	_check("one On Kill gives no warning", editor._error_panel.visible, false)
	editor._add_block(&"on_kill")
	_check("a second On Kill gives a warning", "On Kill: you placed 2" in editor._error_label.text, true)

	var hats: Array = editor.graph.get_children().filter(
		func(c: Node) -> bool: return c is GraphNode and c.get_meta("block_type") == &"on_kill")
	var first_id := StringName(hats[0].name)
	hats[0].raise_request.emit()  # what clicking a block does
	_check("clicking a block doesn't change which On Kill runs",
		editor._build_program_from_graph().find_hat(&"on_kill").id, first_id)
	editor._on_apply()
	editor.open()
	_check("reopening doesn't change it either",
		editor._build_program_from_graph().find_hat(&"on_kill").id, first_id)
	editor._delete_node(editor.graph.get_node(NodePath(first_id)))
	_check("removing the extra clears the warning", editor._error_panel.visible, false)

func _test_unapplied_changes() -> void:
	await _fresh_run()
	BlockCatalog.apply_grant(&"number")
	var dialog: ConfirmationDialog = editor._unapplied_dialog
	var before := weapon.get_program()

	editor.open()
	(editor.graph.get_node(^"shoot") as GraphNode).position_offset += Vector2(50, 0)
	await _press(KEY_B)
	_check("only moving a block closes without asking", editor.visible or dialog.visible, false)

	editor.open()
	editor._add_block(&"number")
	await _press(KEY_B)
	_check("closing with changes asks first", editor.visible and dialog.visible and get_tree().paused, true)
	dialog.get_cancel_button().pressed.emit()
	await get_tree().process_frame  # Godot hides a cancelled dialog at the end of the frame
	_check("Keep Editing stays in the editor", editor.visible and not dialog.visible, true)
	_check("Keep Editing keeps the changes", editor._count_in_graph(&"number"), 1)

	await _press(KEY_B)
	dialog.custom_action.emit(&"discard")
	_check("Discard closes and resumes", editor.visible or dialog.visible or get_tree().paused, false)
	_check("Discard leaves the weapon alone", weapon.get_program(), before)

	editor.open()
	editor._add_block(&"number")
	await _press(KEY_B)
	dialog.get_ok_button().pressed.emit()
	_check("Apply & Close closes and resumes", editor.visible or dialog.visible or get_tree().paused, false)
	_check("Apply & Close updates the weapon", weapon.get_program().find_hat(&"number") != null, true)

	# A changed number is a change too, once it's part of the applied program.
	editor.open()
	for block in editor.graph.get_children():
		if block.has_meta("value_spin"):
			block.get_meta("value_spin").value = 3
	await _press(KEY_B)
	_check("changing a number asks first", dialog.visible, true)
	dialog.hide()

# Every screen must be centred and fully visible at any window size, including when the
# window is resized while that screen is open.
func _test_layouts() -> void:
	var original := get_window().size
	await _fresh_run()
	for size in WINDOW_SIZES:
		await _resize(size)
		var player_pos: Vector2 = player.get_global_transform_with_canvas().origin
		var health := (main.find_child("HealthBar", true, false) as Control).get_global_rect()
		_check("%s: health bar is centred on the player" % size, absf(health.get_center().x - player_pos.x) <= 1.0, true)
		_check("%s: health bar is just below the player" % size, health.position.y > player_pos.y + 32 and health.end.y < player_pos.y + 120, true)
		_check("%s: kill counter is on screen" % size, _on_screen(main.find_child("KillCounter", true, false)), true)

	pause_menu.toggle()
	for size in WINDOW_SIZES:
		await _resize(size)
		_check_centred("%s: pause menu" % size, pause_menu.get_node("Buttons"))
	pause_menu.toggle()

	player.gain_xp(10)
	for size in WINDOW_SIZES:
		await _resize(size)
		var choices := level_up.get_node("Panel/Content/Choices")
		_check_centred("%s: level-up screen" % size, level_up.get_node("Panel/Content"))
		_check("%s: every upgrade card is on screen" % size, choices.get_children().all(_on_screen), true)
	level_up._on_choice_pressed(&"number")

	editor._add_block(&"number")
	editor._request_close()
	for size in WINDOW_SIZES:
		await _resize(size)
		var screen := get_viewport().get_visible_rect()
		var layout: Control = editor.graph.get_parent()
		_check("%s: editor fills the window" % size, layout.get_global_rect().is_equal_approx(screen), true)
		var dialog: ConfirmationDialog = editor._unapplied_dialog
		_check("%s: unapplied-changes dialog is centred" % size,
			(Vector2(dialog.position) + dialog.size / 2.0).distance_to(screen.get_center()) < 24.0, true)
	editor._unapplied_dialog.hide()

	SceneManager.go_to_menu()
	for size in WINDOW_SIZES:
		await _resize(size)
		_check_centred("%s: main menu" % size, get_tree().current_scene.get_node("MenuContainer"))
	await _resize(original)

func _test_death() -> void:
	await _fresh_run()
	player.take_damage(LETHAL)
	player.gain_xp(10)
	player.add_overheal(50)
	_check("no level-up after death", player.current_level, 1)
	_check("no healing after death", player.current_health, 0)
	# Whatever paused the game while dying, the menu must come up running.
	get_tree().paused = true
	await get_tree().create_timer(1.3).timeout
	_check("death returns to the menu", get_tree().current_scene.name, &"MainMenu")
	_check("the menu isn't paused", get_tree().paused, false)
	SceneManager.start_game()
	for i in 3:
		await get_tree().process_frame
	_check("Play starts a new run", get_tree().current_scene.name, &"MainScene")

# === Helpers ===

# Load a new run with spawning and auto-fire off, so only the test makes things happen.
func _fresh_run() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN)
	for i in 3:
		await get_tree().process_frame
	main = get_tree().current_scene
	player = main.get_node("Player")
	weapon = player.get_node("WeaponController")
	enemies = main.get_node("Enemies")
	projectiles = main.get_node("Projectiles")
	level_up = main.get_node("LevelUpScreen")
	editor = main.get_node("BlockEditor")
	pause_menu = main.get_node("PauseMenu")
	main.get_node("Spawner").set_process(false)
	weapon.set_process(false)
	for leftover in enemies.get_children() + projectiles.get_children():
		leftover.free()

func _resize(size: Vector2i) -> void:
	get_window().size = size
	for i in 3:
		await get_tree().process_frame

func _on_screen(control: Control) -> bool:
	return get_viewport().get_visible_rect().encloses(control.get_global_rect())

func _check_centred(what: String, control: Control) -> void:
	var offset := control.get_global_rect().get_center() - get_viewport().get_visible_rect().get_center()
	_check(what + " is centred", offset.length() <= 2.0, true)
	_check(what + " is on screen", _on_screen(control), true)

func _spawn(offset: Vector2) -> Node2D:
	var enemy := ENEMY.instantiate()
	enemy.position = player.global_position + offset
	enemies.add_child(enemy)
	return enemy

# blocks: id -> type. wires: [from_node, from_port, to_node, to_port]. Numbers are 1.
func _use_program(blocks: Dictionary, wires: Array) -> void:
	var program := WeaponProgram.new()
	for id in blocks:
		program.add_node(BlockNode.new(id, blocks[id], {"value": 1} if blocks[id] == &"number" else {}))
	for w in wires:
		program.connect_ports(w[0], w[1], w[2], w[3])
	weapon.set_program(program)

# On Kill -> Damage Area around the nearest enemy.
func _use_kill_blast_program() -> void:
	_use_program({
		&"hat": &"on_kill", &"blast": &"damage_area", &"pos": &"enemy_position",
		&"near": &"find_nearest_enemy", &"one": &"number",
	}, [
		[&"hat", &"next", &"blast", &"exec"], [&"pos", &"pos", &"blast", &"center"],
		[&"near", &"enemy", &"pos", &"of"], [&"one", &"value", &"blast", &"radius"],
	])

func _press(keycode: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = down
		get_viewport().push_input(event)
	await get_tree().process_frame
