extends Node

# Headless regression tests. Run from the project folder with:
#   godot --headless --path . res://tests/run_tests.tscn
# The exit code is the number of failed checks. To run it in parts at the same time, add
# e.g. `-- 1/3`, `-- 2/3` and `-- 3/3`; together they run every test.

const MAIN := "res://Scenes/Main.tscn"
const ENEMY := preload("res://Scenes/enemy.tscn")
const BlockLessons := preload("res://Scripts/block_lessons.gd")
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

# A script error ends the test it's in, and the checks after it never run. Count it as a failure.
class CrashCounter extends Logger:
	var crashes := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String,
			_editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_SCRIPT:
			crashes += 1

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	# Step out of the current-scene slot so tests can change scenes without freeing us.
	get_tree().current_scene = null
	var save := "user://test_progress_%d.cfg" % OS.get_process_id()
	Progress.use_file(save)
	var settings_save := "user://test_settings_%d.cfg" % OS.get_process_id()
	Settings.use_file(settings_save)
	var tests: Array[Callable] = [
		_test_kills,
		_test_level_up_picks,
		_test_offers_are_usable,
		_test_cards_fit,
		_test_loop_caps,
		_test_logic_and_maths_blocks,
		_test_value_circles,
		_test_value_chains,
		_test_enemy_data_blocks,
		_test_action_blocks,
		_test_threads,
		_test_instant_actions,
		_test_lasting_actions,
		_test_character_upgrades,
		_test_enemies_dont_latch,
		_test_movement,
		_test_camera,
		_test_depth,
		_test_hit_reactions,
		_test_glow_limits,
		_test_falling_apart,
		_test_boss_falls,
		_test_pacing,
		_test_stage,
		_test_new_enemies,
		_test_infinite_loop,
		_test_stage_select,
		_test_continuing,
		_test_algorithm_enemies,
		_test_worst_case,
		_test_vector_puzzle,
		_test_linear_enemies,
		_test_singular_matrix,
		_test_algorithm_blocks,
		_test_linear_blocks,
		_test_pretrained_models,
		_test_curve,
		_test_calculus_enemies,
		_test_divergence,
		_test_calculus_blocks,
		_test_timer,
		_test_overlays,
		_test_duplicate_event_warning,
		_test_unapplied_changes,
		_test_layouts,
		_test_saved_options,
		_test_options_menu,
		_test_options_from_pause,
		_test_color_filter,
		_test_changing_keys,
		_test_saved_keys,
		_test_shown_keys,
		_test_larger_text,
		_test_reduced_flashing,
		_test_reduced_motion,
		_test_death,
		_test_sound_limits,
		_test_run_sounds,
		_test_boss_sounds,
		_test_linear_sounds,
		_test_calculus_sounds,
		_test_editor_sounds,
	]
	var part := _part_to_run()
	var counter := CrashCounter.new()
	OS.add_logger(counter)
	for i in tests.size():
		if i % part[1] == part[0]:
			await tests[i].call()
	OS.remove_logger(counter)
	_check("no test stopped early because of a script error", counter.crashes, 0)
	for path in [save, settings_save]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	print("%d check(s) failed" % _failures)
	get_tree().quit(_failures)

# [part index, number of parts]; everything unless the command line says otherwise.
func _part_to_run() -> Array[int]:
	for arg in OS.get_cmdline_user_args():
		var numbers := arg.split("/")
		if numbers.size() == 2 and int(numbers[0]) >= 1 and int(numbers[0]) <= int(numbers[1]):
			return [int(numbers[0]) - 1, int(numbers[1])]
	return [0, 1]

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

	# Nothing to wire up after a character upgrade, unless a block was picked as well.
	for picked in [[&"weights", &"caching"], [&"train", &"weights"]]:
		await _fresh_run()
		for i in 8:
			_spawn(Vector2(200, i * 40)).take_damage(LETHAL)
		for id in picked:
			level_up._on_choice_pressed(id)
		_check("picking %s opens the editor" % " then ".join(picked), editor.visible, picked.has(&"train"))
		_check("picking %s pauses only for the editor" % " then ".join(picked), get_tree().paused, editor.visible)

# Play many random runs and check that every card offered can be used straight away.
func _test_offers_are_usable() -> void:
	var problems := {}
	var seen := {}
	BlockCatalog.reset()
	BlockCatalog.stage = 0
	_check("later stages' blocks aren't offered in the first", BlockCatalog._usable_grants().any(func(g: Array) -> bool: return g.has(&"sort")), false)
	BlockCatalog.stage = 99  # everything
	for run in 60:
		BlockCatalog.reset()
		var last_ids: Array = []
		for level in 20:
			# Everything that could be offered now, so nothing depends on a rare card turning up.
			for grant in BlockCatalog._usable_grants():
				for type in grant:
					seen[type] = true
					var why := _why_unusable(type, PackedStringArray(grant))
					if why != "":
						problems["%s: %s" % ["+".join(grant), why]] = true
			var cards := BlockCatalog.get_random_grants(3)
			var ids := cards.map(func(c: Dictionary) -> StringName: return c["id"])
			if cards.size() != 3:
				problems["only %d cards offered" % cards.size()] = true
			if ids.size() == 3 and (ids[0] == ids[1] or ids[1] == ids[2] or ids[0] == ids[2]):
				problems["duplicate card"] = true
			if ids.any(func(id: StringName) -> bool: return last_ids.has(id)) and level < 5:
				problems["card repeated from the last offer"] = true
			var topics := {}
			for card in cards:
				topics[card["topic"]] = true
			if not ids.any(func(id: StringName) -> bool: return BlockCatalog.is_action(String(id).split("+")[0])):
				problems["no action in an offer"] = true
			if not ids.any(func(id: StringName) -> bool: return BlockCatalog.Upgrades.ALL.has(id)):
				problems["no character upgrade in an offer"] = true
			if topics.size() < 3:
				problems["fewer than 3 topics in an offer"] = true
			last_ids = ids
			# Half the runs go for wiring blocks, to reach the ones that need others first.
			var wiring := ids.filter(func(id: StringName) -> bool:
				return BlockCatalog.has_spec(String(id).split("+")[0]) and not BlockCatalog.is_action(String(id).split("+")[0]))
			BlockCatalog.apply_grant(ids.pick_random() if run % 2 == 0 or wiring.is_empty() else wiring.pick_random())
	_check("every offered card is usable, distinct and varied", problems.keys(), [])
	var never := BlockCatalog._specs.keys().filter(
		func(t: StringName) -> bool: return not seen.has(t))
	_check("every character upgrade can be offered", seen.has_all(BlockCatalog.Upgrades.ALL.keys()), true)
	# These two are owned from the start, and a second copy of either would do nothing.
	for type in BlockCatalog.ONE_IS_ENOUGH:
		BlockCatalog.apply_grant(type)
	_check("no second copy of actions that don't add up", BlockCatalog._usable_grants().filter(
		func(g: Array) -> bool: return BlockCatalog.ONE_IS_ENOUGH.has(g[0])), [])
	_check("every other block can be offered", never, [&"on_fire_tick", &"find_nearest_enemy"])

	BlockCatalog.reset()
	_check("upgrades aren't offered before they help", _offered_upgrades(), [])
	for type in [&"repeat", &"while", &"train"]:
		BlockCatalog.apply_grant(type)
	_check("upgrades are offered once they help", _offered_upgrades(), [BlockCatalog.GRANT_COMPLEXITY, BlockCatalog.GRANT_THREADS])
	BlockCatalog.reset()

func _offered_upgrades() -> Array:
	var grants := BlockCatalog._usable_grants()
	return [BlockCatalog.GRANT_COMPLEXITY, BlockCatalog.GRANT_THREADS].filter(func(id: StringName) -> bool: return grants.has([id]))

# Judged from the ports alone, separately from the rules the catalog uses.
func _why_unusable(type: StringName, added: PackedStringArray) -> String:
	if type == BlockCatalog.GRANT_COMPLEXITY:
		return ""
	if BlockCatalog.Upgrades.ALL.has(type):
		return "" if BlockCatalog._ranks.get(type, 0) < BlockCatalog.Upgrades.ALL[type]["max"] else "already at its highest rank"
	if type == BlockCatalog.GRANT_THREADS:
		var actions := 0
		for t in BlockCatalog.get_owned_types():
			if BlockCatalog.is_action(t):
				actions += BlockCatalog.get_owned(t)
		return "" if actions >= BlockCatalog.threads + 1 else "no action for the new thread"
	var others := BlockCatalog.get_owned_types()
	for t in added:
		others.append(StringName(t))
	others = others.filter(func(t: StringName) -> bool: return t != type and t != BlockCatalog.GRANT_COMPLEXITY)
	if type == &"change_variable" and not others.any(func(t: StringName) -> bool:
			return t != &"variable" and BlockCatalog.get_spec(t)["rows"].any(func(row: Dictionary) -> bool:
				return row["right"].get("kind", -1) == BlockCatalog.KIND_NUMBER)):
		return "x could only be added to itself"
	var makes := {}
	var takes := {}
	for t in others:
		for row in BlockCatalog.get_spec(t)["rows"]:
			if not row["right"].is_empty():
				makes[row["right"]["kind"]] = true
			if not row["left"].is_empty():
				takes[row["left"]["kind"]] = true
	for row in BlockCatalog.get_spec(type)["rows"]:
		if not row["left"].is_empty() and row["left"]["kind"] != BlockCatalog.KIND_EXEC and not makes.has(row["left"]["kind"]):
			return "nothing can feed '%s'" % row["left"]["name"]
		if not row["right"].is_empty() and row["right"]["kind"] != BlockCatalog.KIND_EXEC and not takes.has(row["right"]["kind"]):
			return "nothing can use its output"
	return ""

func _test_cards_fit() -> void:
	await _fresh_run()
	await _check_cards_fit("100%")

func _check_cards_fit(text_size: String) -> void:
	var cards: Array = []
	var upgrades := [BlockCatalog.GRANT_COMPLEXITY, BlockCatalog.GRANT_THREADS] + BlockCatalog.Upgrades.ALL.keys()
	for type in BlockCatalog._specs.keys() + upgrades:
		var grant: Array = [type]
		if not upgrades.has(type) and type != &"on_fire_tick":
			var bundle: Array = BlockCatalog._bundle_for(type)
			grant = bundle if not bundle.is_empty() else grant
		cards.append(BlockCatalog._grant_card(grant))
	level_up.show_choices(cards)
	for i in 3:
		await get_tree().process_frame
	var too_tall: Array = []
	for btn in level_up.choices_container.get_children():
		if btn.get_child(0).get_combined_minimum_size().y > btn.custom_minimum_size.y:
			too_tall.append(btn.get_child(0).get_child(0).get_child(2).text)
	_check("%s: the text fits on all %d cards" % [text_size, cards.size()], too_tall, [])
	_check("every card has a picture", cards.filter(func(c: Dictionary) -> bool: return not ResourceLoader.exists(c["picture"])).map(func(c: Dictionary) -> String: return c["title"]), [])
	level_up.visible = false
	get_tree().paused = false

func _test_logic_and_maths_blocks() -> void:
	await _fresh_run()
	for row in [
		[&"add", 2, 3, 5.0], [&"add", 80, 70, 100.0], [&"multiply", 4, 5, 20.0], [&"multiply", 50, 50, 100.0],
	]:
		_check("%s(%d, %d)" % [row[0], row[1], row[2]], _evaluate(row[0], {&"a": row[1], &"b": row[2]}), row[3])
	_check("perceptron fires above its threshold", _evaluate(&"perceptron", {&"a": 3, &"b": 3, &"threshold": 5}), true)
	_check("perceptron stays quiet at its threshold", _evaluate(&"perceptron", {&"a": 2, &"b": 3, &"threshold": 5}), false)

	# Truth tables, with 2 > 1 as true and 2 < 1 as false.
	for a in [true, false]:
		for b in [true, false]:
			_check("%s and %s" % [a, b], _evaluate_logic(&"and", a, b), a and b)
			_check("%s or %s" % [a, b], _evaluate_logic(&"or", a, b), a or b)
		_check("not %s" % a, _evaluate_logic(&"not", a, a), not a)

	var heads := 0
	var hits := 0
	for i in 4000:
		heads += int(_evaluate(&"coin_flip", {}))
		hits += int(_evaluate(&"one_in_n", {&"n": 5}))
	_check("coin flip is about 50%", absf(heads / 4000.0 - 0.5) < 0.05, true)
	_check("1 in 5 is about 20%", absf(hits / 4000.0 - 0.2) < 0.04, true)

	weapon.variable = 0.0
	_use_program({&"hat": &"on_fire_tick", &"inc": &"change_variable", &"one": &"number"},
		[[&"hat", &"next", &"inc", &"exec"], [&"one", &"value", &"inc", &"amount"]])
	for i in 3:
		weapon.execute()
	_check("x remembers its value between events", weapon.variable, 3.0)
	_check("Variable reads x", _evaluate(&"variable", {}), 3.0)
	weapon.variable = 99.5
	weapon.execute()
	_check("x stops at 100", weapon.variable, 100.0)

# A value wired back into itself used to freeze the game.
func _test_value_circles() -> void:
	for types in [[&"add", &"multiply"], [&"or", &"and"]]:
		await _fresh_run()
		for type in types + [&"number", &"coin_flip", &"heal_self", &"if"]:
			BlockCatalog.apply_grant(type)
		editor.open()
		var first := _place(types[0], Vector2(100, 400))
		var second := _place(types[1], Vector2(400, 400))
		var source := _place(&"number" if types[0] == &"add" else &"coin_flip", Vector2(100, 600))
		editor._on_connection_request(first, 0, first, 0)
		_check("%s can't feed itself" % types[0], editor.graph.is_node_connected(first, 0, first, 0), false)
		_check("the editor says why", "circle" in editor._error_label.text, true)
		editor._on_connection_request(first, 0, second, 0)
		editor._on_connection_request(first, 0, second, 1)
		_check("%s can feed both inputs of %s" % types, [editor.graph.get_connection_count(first, 0), "circle" in editor._error_label.text], [2, false])
		editor._on_connection_request(source, 0, first, 1)
		editor._on_connection_request(second, 0, first, 1)
		_check("%s can't feed back into %s" % [types[1], types[0]], [editor.graph.is_node_connected(second, 0, first, 1), "circle" in editor._error_label.text], [false, true])
		_check("the refused wire leaves the old one", editor.graph.is_node_connected(source, 0, first, 1), true)
		editor._on_apply()

	# Should a circle get into a program some other way, it still has to finish.
	for types in [[&"add", &"add", &"heal_self", &"amount"], [&"or", &"or", &"if", &"cond"]]:
		_use_program({&"hat": &"on_fire_tick", &"a": types[0], &"b": types[1], &"user": types[2]}, [
			[&"hat", &"next", &"user", &"exec"], [&"a", &"result", &"user", types[3]],
			[&"a", &"result", &"b", &"a"], [&"a", &"result", &"b", &"b"],
			[&"b", &"result", &"a", &"a"], [&"b", &"result", &"a", &"b"],
		])
		_check("a circle of %s finishes" % types[0], _time_event_ms() < 1000, true)

# Each block feeding both inputs of the next must not double the work every time.
func _test_value_chains() -> void:
	await _fresh_run()
	var blocks := {&"hat": &"on_fire_tick", &"set": &"set_variable", &"tiny": &"number"}
	var wires := [[&"hat", &"next", &"set", &"exec"]]
	var last := [&"tiny", &"value"]
	for i in 40:
		var id := StringName("add_%d" % i)
		blocks[id] = &"add"
		wires += [[last[0], last[1], id, &"a"], [last[0], last[1], id, &"b"]]
		last = [id, &"result"]
	_use_program(blocks, wires + [[last[0], last[1], &"set", &"value"]])
	_check("a chain of 40 A + B is quick", _time_event_ms() < 1000, true)
	_check("each block in it is worked out once", weapon._interpreter._data_reads, 41)
	_check("and it gives the right answer", weapon.variable, 100.0)
	weapon.execute()
	_check("the count starts again each event", weapon._interpreter._data_reads, 41)

	# x changes during the event, so what one statement read can't be reused by the next.
	weapon.variable = 1.0
	_use_program({&"hat": &"on_fire_tick", &"first": &"change_variable", &"second": &"change_variable", &"x": &"variable"}, [
		[&"hat", &"next", &"first", &"exec"], [&"first", &"next", &"second", &"exec"],
		[&"x", &"value", &"first", &"amount"], [&"x", &"value", &"second", &"amount"],
	])
	weapon.execute()
	_check("each statement reads x again", weapon.variable, 4.0)

	# One coin wired into both sides is still two flips: heads twice is 25%, not 50%.
	var program := WeaponProgram.new()
	var both := program.add_node(BlockNode.new(&"both", &"and"))
	program.add_node(BlockNode.new(&"coin", &"coin_flip"))
	for side in [&"a", &"b"]:
		program.connect_ports(&"coin", &"heads", &"both", side)
	var heads := 0
	for i in 4000:
		heads += int(BlockInterpreter.new(program, weapon)._eval_data(both, &""))
	_check("a coin is flipped for every read", absf(heads / 4000.0 - 0.25) < 0.05, true)

	# So a chain that depends on a coin does double its work each time, up to a limit. All
	# of these are false, which makes every OR read both of its sides.
	blocks = {&"hat": &"on_fire_tick", &"if": &"if", &"coin": &"coin_flip", &"never": &"and"}
	wires = [[&"hat", &"next", &"if", &"exec"], [&"coin", &"heads", &"never", &"a"]]
	last = [&"never", &"result"]
	for i in 25:
		var id := StringName("or_%d" % i)
		blocks[id] = &"or"
		wires += [[last[0], last[1], id, &"a"], [last[0], last[1], id, &"b"]]
		last = [id, &"result"]
	_use_program(blocks, wires + [[last[0], last[1], &"if", &"cond"]])
	_check("a chain of 25 random ORs is quick", _time_event_ms() < 1000, true)
	_check("because it stops at the limit", weapon._interpreter._data_reads, BlockInterpreter.MAX_DATA_READS)

# How long one event takes, in milliseconds.
func _time_event_ms() -> int:
	var started := Time.get_ticks_msec()
	weapon.execute()
	return Time.get_ticks_msec() - started

func _test_enemy_data_blocks() -> void:
	await _fresh_run()
	_check("no enemies: Damage Area has no centre", [_evaluate(&"average_position", {}), _evaluate(&"cluster_center", {})], [null, null])
	_check("no enemies: no target", [_evaluate(&"weakest_enemy", {}), _evaluate(&"outlier_enemy", {})], [null, null])
	player.global_position = Vector2.ZERO
	player.take_damage(50)
	_use_program({&"hat": &"on_fire_tick", &"heal": &"heal_self", &"far": &"closest_enemy_distance"},
		[[&"hat", &"next", &"heal", &"exec"], [&"far", &"distance", &"heal", &"amount"]])
	weapon.execute()
	_check("healing by an infinite distance can't hurt", player.current_health >= 50, true)

	# A tight group of three near (300, 0) and one far away at (-600, 0).
	var a := _spawn(Vector2(290, 0))
	var b := _spawn(Vector2(300, 0))
	var c := _spawn(Vector2(310, 0))
	var loner := _spawn(Vector2(-600, 0))
	a.current_health = 5
	c.current_health = 90
	_check("Weakest Enemy", _evaluate(&"weakest_enemy", {}), a)
	_check("Strongest Enemy", _evaluate(&"strongest_enemy", {}), c)
	_check("Outlier Enemy", _evaluate(&"outlier_enemy", {}), loner)
	_check("Average Distance", _evaluate(&"average_distance", {}), 375.0)
	_check("Average Position", _evaluate(&"average_position", {}), Vector2(75, 0))
	_check("Cluster Center ignores the loner", _evaluate(&"cluster_center", {}), b.global_position)

func _test_action_blocks() -> void:
	await _fresh_run()
	player.global_position = Vector2.ZERO
	for offset in [Vector2(100, 0), Vector2(0, 200), Vector2(-300, 0), Vector2(0, -400)]:
		_spawn(offset)
	_use_program({&"hat": &"on_fire_tick", &"knn": &"shoot_k_nearest", &"k": &"number"},
		[[&"hat", &"next", &"knn", &"exec"], [&"k", &"value", &"knn", &"k"]], 3)
	weapon.execute()
	var aims := projectiles.get_children().map(func(p: Node) -> Vector2: return p.direction.round())
	_check("Shoot K Nearest aims straight at the 3 closest", aims, [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)])

	_use_program({&"hat": &"on_fire_tick", &"train": &"train"}, [[&"hat", &"next", &"train", &"exec"]])
	var untrained: int = weapon._current_damage()
	for i in 50:
		weapon.execute()
	var halfway: int = weapon._current_damage()
	for i in 2000:
		weapon.execute()
	_check("Train raises damage", halfway > untrained, true)
	_check("the first 50 Trains help more than the rest", halfway - untrained > untrained * 2 - halfway, true)
	_check("Train never passes double damage", weapon._current_damage() <= untrained * 2, true)

# Splitting one output into several branches needs a thread for each.
func _test_threads() -> void:
	await _fresh_run()
	player.global_position = Vector2.ZERO
	for offset in [Vector2(100, 0), Vector2(0, 200), Vector2(-300, 0)]:
		_spawn(offset)
	for type in [&"damage_area", &"cluster_center", &"enemy_count", &"shoot_k_nearest"]:
		BlockCatalog.apply_grant(type)
	editor.open()
	var area := _place(&"damage_area", Vector2(500, 300))
	var cluster := _place(&"cluster_center", Vector2(150, 400))
	var count := _place(&"enemy_count", Vector2(200, 550))
	var knn := _place(&"shoot_k_nearest", Vector2(520, 500))
	editor._on_connection_request(cluster, 0, area, 1)
	editor._on_connection_request(count, 0, area, 2)
	editor._on_connection_request(count, 0, knn, 1)
	_check("one value can feed several blocks", editor._error_panel.visible, false)

	editor._on_connection_request(&"hat", 0, area, 0)
	_check("one thread: a second branch is refused", _branches_from_hat(), 1)
	_check("one thread: the editor says why", "One thread" in editor._error_label.text, true)
	editor._on_connection_request(&"shoot", 0, area, 0)
	editor._on_connection_request(area, 0, knn, 0)
	_check("the message clears after the next edit", editor._error_panel.visible, false)
	_check("a chain of 3 shows its reload time", "Reload: 1.4s " in editor._status.text, true)
	editor._on_apply()
	weapon.execute()
	_check("chained: all three actions run", [_count_shots(), _count_hurt() > 0], [4, true])
	_check("chained: reload is as shown", is_equal_approx(weapon._reload, 1.4), true)

	# The same program split three ways: same work, done sooner.
	BlockCatalog.apply_grant(BlockCatalog.GRANT_THREADS)
	BlockCatalog.apply_grant(BlockCatalog.GRANT_THREADS)
	_check("each Multithreading adds a thread", BlockCatalog.threads, 3)
	for p in projectiles.get_children():
		p.free()
	editor.open()
	editor._on_connection_request(&"hat", 0, area, 0)
	editor._on_connection_request(&"hat", 0, knn, 0)
	_check("three threads: three branches are allowed", _branches_from_hat(), 3)
	_check("three threads: the shown reload is shorter", "Reload: 1.0s " in editor._status.text, true)
	editor._on_apply()
	var health_before: int = enemies.get_children().map(func(e: Node) -> int: return e.current_health).reduce(func(x: int, y: int) -> int: return x + y)
	weapon.execute()
	var health_after: int = enemies.get_children().map(func(e: Node) -> int: return e.current_health).reduce(func(x: int, y: int) -> int: return x + y)
	_check("three threads: every branch runs", [_count_shots(), health_after < health_before], [4, true])
	_check("three threads: reload is as shown", is_equal_approx(weapon._reload, 1.0), true)

	# Five frames a second, like on a very slow computer. The shot is fast, so moving once
	# per frame would carry it from one side of the enemy to the other.
	await _fresh_run()
	player.global_position = Vector2.ZERO
	_spawn(Vector2(320, 0)).speed = 0.0
	Engine.max_fps = 5
	await get_tree().process_frame
	weapon.spawn_shot(Vector2.ZERO, Vector2.RIGHT, 13).speed = 1600.0
	await get_tree().create_timer(1.0).timeout
	Engine.max_fps = 0
	_check("shots don't skip past enemies when frames are slow", _count_hurt(), 1)

	# The fire timer really uses it.
	weapon._timer = 0.0
	weapon._physics_process(0.01)
	_check("the next shot waits for the reload", is_equal_approx(weapon._timer, 1.0), true)

	await _fresh_run()
	_spawn(Vector2(200, 0))
	_use_program(_BOOST_BLOCKS, _BOOST_WIRES + [
		[&"hat", &"next", &"boost", &"exec"], [&"hat", &"next", &"shoot", &"exec"]])
	weapon.execute()
	_check("a boost doesn't reach other branches", projectiles.get_child(-1).damage, 13)
	_use_program(_BOOST_BLOCKS, _BOOST_WIRES + [
		[&"hat", &"next", &"boost", &"exec"], [&"boost", &"next", &"shoot", &"exec"]])
	weapon.execute()
	_check("a boost reaches later blocks on its branch", projectiles.get_child(-1).damage, 26)

	_use_program({&"hat": &"on_fire_tick", &"stop": &"return", &"train": &"train"},
		[[&"hat", &"next", &"stop", &"exec"], [&"hat", &"next", &"train", &"exec"]])
	weapon.execute()
	_check("Return leaves other branches running", weapon._training > 0.0, true)

	_use_program({&"hat": &"on_fire_tick", &"loop": &"repeat", &"five": &"number", &"train": &"train"},
		[[&"hat", &"next", &"loop", &"exec"], [&"five", &"value", &"loop", &"times"], [&"loop", &"body", &"train", &"exec"]], 5)
	weapon.execute()
	_check("each action in a loop takes time", is_equal_approx(weapon._reload, 1.8), true)

const _BOOST_BLOCKS := {
	&"hat": &"on_fire_tick", &"boost": &"boost_damage", &"hp": &"player_health_percent",
	&"shoot": &"shoot_toward", &"near": &"find_nearest_enemy",
}
const _BOOST_WIRES := [[&"hp", &"percent", &"boost", &"percent"], [&"near", &"enemy", &"shoot", &"target"]]

func _branches_from_hat() -> int:
	return editor.graph.get_connection_list().filter(func(c: Dictionary) -> bool: return c["from_node"] == &"hat").size()

# Damage Area's flash shares the container, so count only the shots.
func _count_shots() -> int:
	return projectiles.get_children().filter(func(p: Node) -> bool: return p is Area2D).size()

func _count_hurt() -> int:
	return enemies.get_children().filter(func(e: Node) -> bool: return e.current_health < e.max_health).size()

func _test_instant_actions() -> void:
	await _action_scene(&"broadcast", [Vector2(300, 0)])
	_check("Broadcast fires 8 ways", _count_shots(), 8)

	await _action_scene(&"linked_list", [Vector2(100, 0), Vector2(250, 0), Vector2(400, 0), Vector2(-500, 0)])
	_check("Linked List jumps along nearby enemies only", _hurt_flags(), [true, true, true, false])

	await _action_scene(&"bell_curve", [Vector2(300, 0)])
	_check("Bell Curve fires 5 shots", _count_shots(), 5)

	await _action_scene(&"top_three", [Vector2(100, 0), Vector2(200, 0), Vector2(300, 0), Vector2(400, 0)], [20, 50, 60, 70])
	_check("Top 3 hits the healthiest three", _hurt_flags([20, 50, 60, 70]), [false, true, true, true])

	await _action_scene(&"prune", [Vector2(100, 0), Vector2(200, 0)], [9, 10])  # 30% of 32 is 9.6
	_check("Prune removes only the weak", player.kill_count, 1)

	# Three on a steep line and one well off it.
	await _action_scene(&"regression_line", [Vector2(100, -300), Vector2(110, 0), Vector2(100, 300), Vector2(190, 0)])
	_check("Regression Line hits what's near the line", _hurt_flags(), [true, true, true, false])
	await _action_scene(&"regression_line", [Vector2(200, 100)])
	_check("Regression Line works with one enemy", _hurt_flags(), [true])

	await _action_scene(&"monte_carlo", [])
	_check("Monte Carlo sets off 6 explosions", projectiles.get_child_count(), 6)

	# None of them may fail when there's nothing to hit.
	for type in BlockCatalog._specs:
		if BlockCatalog.is_action(type):
			await _action_scene(type, [])
	_check("every action copes with an empty map", player.current_health, player.max_health)

func _test_lasting_actions() -> void:
	await _action_scene(&"sleep", [Vector2(300, 0), Vector2(340, 0), Vector2(-300, 0)])
	var before := _enemy_positions()
	await _physics(10)
	var after := _enemy_positions()
	_check("Sleep freezes the target and its neighbour", [after[0] == before[0], after[1] == before[1], after[2] == before[2]], [true, true, false])

	await _action_scene(&"memory_leak", [Vector2(600, 0)], [200])
	enemies.get_child(0).speed = 0.0
	_check("Memory Leak does nothing at first", enemies.get_child(0).current_health, 200)
	Engine.time_scale = 8.0
	await get_tree().create_timer(6.0).timeout
	Engine.time_scale = 1.0
	_check("Memory Leak drains two shots of damage", enemies.get_child(0).current_health, 200 - 26)

	await _action_scene(&"filter_nearby", [Vector2(100, 0), Vector2(400, 0)])
	await _physics(20)
	_check("Filter Nearby pushes only close enemies away", [_enemy_positions()[0].x > 150, _enemy_positions()[1].x < 400], [true, true])

	await _action_scene(&"group_by", [Vector2(400, 0), Vector2(400, 90), Vector2(490, 90)])
	var spread: float = _enemy_positions()[0].distance_to(_enemy_positions()[2])
	await _physics(20)
	_check("Group By pulls a crowd together", _enemy_positions()[0].distance_to(_enemy_positions()[2]) < spread * 0.6, true)

	await _action_scene(&"background_bot", [Vector2(400, 0)])
	weapon.execute()
	weapon.execute()
	weapon.execute()
	_check("there are at most 3 bots", get_tree().get_nodes_in_group("helper_bots").size(), 3)
	await _physics(2)
	_check("bots shoot by themselves", _count_shots(), 3)

	await _action_scene(&"breakpoint", [Vector2(300, 0), Vector2(330, 0)])
	await _physics(3)
	_check("a Breakpoint waits", _count_hurt(), 0)
	# The player is still standing on it, which keeps the enemy from getting any closer.
	enemies.get_child(0).position = Vector2(45, 0)
	enemies.get_child(1).position = Vector2(85, 0)
	await _physics(3)
	_check("a Breakpoint destroys everything around it", player.kill_count, 2)
	_check("a Breakpoint only goes off once", get_tree().get_nodes_in_group("breakpoints").size(), 0)

	await _action_scene(&"try_catch", [])
	player.take_damage(10)
	_check("Try / Catch blocks a hit", player.current_health, 100)
	weapon.execute()
	player.take_damage(10)
	_check("Try / Catch has to recharge", player.current_health, 90)

	await _action_scene(&"overclock", [])
	_check("Overclock speeds you up", is_equal_approx(player.current_speed(), player.speed * 1.4), true)
	player._speed_time = 0.0
	_check("Overclock wears off", player.current_speed(), player.speed)

	# Real shots: one that splits, and one that has to curve.
	await _action_scene(&"recursion", [Vector2(80, 0)], [500])
	var hit_body := enemies.get_child(0)
	projectiles.get_child(0)._on_body_entered(hit_body)
	await get_tree().process_frame
	var damages := projectiles.get_children().map(func(p: Node) -> int: return p.damage)
	_check("Recursive Shot splits into two smaller shots", damages, [6, 6])
	_check("the smaller shots split once more", projectiles.get_children().map(func(p: Node) -> int: return p.splits), [1, 1])

	await _action_scene(&"gradient_shot", [Vector2(300, 0)])
	enemies.get_child(0).position = Vector2(200, 200)
	enemies.get_child(0).speed = 0.0
	Engine.time_scale = 4.0
	await get_tree().create_timer(2.5).timeout
	Engine.time_scale = 1.0
	_check("Gradient Shot follows a target that moved", _count_hurt(), 1)

# An enemy touching the player must only move under its own power, whichever side it's on.
# In Godot's platformer movement mode, one above was carried along as if standing on them.
func _test_enemies_dont_latch() -> void:
	const FRAMES := 20
	for side in [["above", Vector2(0, -50), "move_right"], ["above", Vector2(0, -50), "move_down"],
			["below", Vector2(0, 55), "move_right"], ["below", Vector2(0, 55), "move_up"],
			["left", Vector2(-50, 0), "move_down"], ["right", Vector2(50, 0), "move_down"]]:
		await _fresh_run()
		var enemy := _spawn(side[1])
		await _physics(10)
		var touching := player.global_position.distance_to(enemy.global_position)
		var enemy_start := enemy.global_position
		var player_start := player.global_position
		Input.action_press(side[2])
		await _physics(FRAMES)
		Input.action_release(side[2])
		var what := "enemy %s, %s: " % [side[0], side[2]]
		_check(what + "starts out touching", touching < 52.0, true)
		_check(what + "the player gets away", player.global_position.distance_to(player_start) > 80.0, true)
		_check(what + "the enemy isn't carried along",
			enemy.global_position.distance_to(enemy_start) <= enemy.speed * FRAMES / 60.0 + 3.0, true)

func _test_movement() -> void:
	await _fresh_run()
	Input.action_press("move_right")
	await _physics(3)
	var starting: float = player.velocity.length()
	await _physics(5)
	_check("the player gets going softly, up to the same speed as ever", [starting > 0.0 and starting < player.speed, player.velocity], [true, Vector2(player.speed, 0)])
	Input.action_release("move_right")
	await _physics(8)
	_check("and comes to a stop", player.velocity, Vector2.ZERO)

func _test_camera() -> void:
	for reduced in [false, true]:
		await _fresh_run()
		Settings.change("reduce_motion", reduced)
		var camera: Camera2D = player.get_node("Camera2D")
		Input.action_press("move_right")
		await _physics(60)
		_check("reduced motion %s: the camera trails behind: %s" % [reduced, not reduced], [camera.offset.x < -20.0, camera.offset.length() <= camera.MAX_TRAIL], [not reduced, true])
		var middle := get_viewport().get_visible_rect().size / 2.0
		_check("and that's how far off the middle the player is", (player.get_global_transform_with_canvas().origin - middle + camera.offset).length() < 6.0, true)
		Input.action_release("move_right")
		await _physics(60)
		_check("and it settles on the player", camera.offset.length() < 0.5, true)
		player.take_damage(5)
		await _physics(2)
		_check("reduced motion %s: getting hurt shakes it: %s" % [reduced, not reduced], camera.offset.length() > 0.3, not reduced)
		await _physics(15)
		_check("but only for a moment", camera.offset.length() < 0.5, true)
	Settings.reset()

# Whoever stands lower on the screen is in front, and warnings stay above everyone.
func _test_depth() -> void:
	await _fresh_run()
	_check("the player and enemies are sorted by depth", [main.y_sort_enabled, enemies.y_sort_enabled, player.z_index, enemies.z_index], [true, true, 0, 0])
	var searcher := _add_enemy_scene("res://Scenes/binary_searcher.tscn", Vector2(300, 0))
	_check("effects are under everyone, shots and warnings above", [main.get_node("Effects").z_index < 0, projectiles.z_index > 0, searcher._marker.z_index > projectiles.z_index], [true, true, true])

func _test_hit_reactions() -> void:
	for reduced in [false, true]:
		await _fresh_run()
		Settings.change("reduce_motion", reduced)
		Settings.change("reduce_flashing", reduced)
		var effects: Node2D = main.get_node("Effects")
		var enemy := _spawn(Vector2(300, 0))
		var sprite: Sprite2D = enemy.get_node("Sprite2D")
		var scale_before := sprite.scale
		await _physics(1)
		var at := enemy.global_position
		enemy.hit_by(5, Vector2.RIGHT, Color.RED)
		_check("a hit still does its damage", enemy.current_health, enemy.max_health - 5)
		_check("and leaves sparks in the block's color", [effects.sparks.size(), effects.sparks[0].color], [3, Color.RED])
		await _physics(1)
		await get_tree().process_frame
		_check("reduced %s: the enemy squashes and jolts: %s" % [reduced, not reduced], [sprite.scale != scale_before, sprite.position.x > 0.0], [not reduced, not reduced])
		_check("reduced %s: it brightens, or dims instead" % reduced, enemy.modulate.r < 1.0 if reduced else enemy.modulate.r > 1.0, true)
		_check("but it isn't really pushed", enemy.global_position.x <= at.x, true)
		await _physics(15)
		await get_tree().process_frame
		_check("and then it's back to normal", [sprite.scale, sprite.position, enemy.modulate], [scale_before, Vector2.ZERO, Color.WHITE])
	Settings.reset()

	# An attack that does nothing shows nothing.
	await _fresh_run()
	var effects: Node2D = main.get_node("Effects")
	var boss := _add_enemy_scene("res://Scenes/infinite_loop.tscn", Vector2(300, 0))
	boss.current_health = 1
	boss.hit_by(50, Vector2.RIGHT, Color.RED)
	_check("a hit without damage leaves no sparks", effects.sparks.size(), 0)

	# The color is that of the block's subject, also when the shot lands much later.
	BlockCatalog.apply_grant(&"monte_carlo")
	weapon.action_ran.emit(&"monte_carlo", 1)
	var shot := weapon.spawn_shot(player.global_position, Vector2.RIGHT, 5)
	weapon.action_ran.emit(&"shoot_toward", 1)
	_check("a shot keeps the color of its block", shot.color, BlockLessons.TOPICS[&"statistics"]["color"])

func _test_glow_limits() -> void:
	await _fresh_run()
	var effects: Node2D = main.get_node("Effects")
	for i in 30:
		_spawn(Vector2(200 + i % 6 * 40, i / 6 * 40)).hit_by(1, Vector2.RIGHT, Color.WHITE)
	var glowing := enemies.get_children().filter(func(e: Node2D) -> bool: return e._glow > 0.0).size()
	_check("a big blast makes only some enemies brighten", glowing, int(effects.MAX_GLOWS))
	_check("but all of them flinch", enemies.get_children().all(func(e: Node2D) -> bool: return e._flinch > 0.0), true)
	_check("and sparks have a limit", effects.sparks.size() <= effects.MAX_SPARKS, true)
	await _fresh_run()
	var enemy := _spawn(Vector2(300, 0))
	enemy.max_health = 9999
	enemy.current_health = 9999
	var glows := 0
	for i in 60:
		glows += int(enemy.flinch(Vector2.RIGHT, true))
		await _physics(1)
	_check("hit without end, an enemy brightens at most 3 times a second", glows <= 3, true)

func _test_falling_apart() -> void:
	for reduced in [false, true]:
		await _fresh_run()
		Settings.change("reduce_motion", reduced)
		var effects: Node2D = main.get_node("Effects")
		_spawn(Vector2(300, 100)).hit_by(LETHAL, Vector2.RIGHT, Color.WHITE)
		_check("reduced motion %s: a fallen enemy leaves pieces, and light: %s" % [reduced, not reduced], [effects.pieces.size(), effects.lights.size()], [4, 0 if reduced else 1])
		var at: Vector2 = effects.pieces[0].at
		await _physics(5)
		_check("reduced motion %s: the pieces move: %s" % [reduced, not reduced], effects.pieces[0].at != at, not reduced)
		await _physics(60)
		_check("and all of it goes away", [effects.pieces.size(), effects.lights.size(), effects.sparks.size()], [0, 0, 0])
		for i in 60:
			_spawn(Vector2(300, i)).hit_by(LETHAL, Vector2.RIGHT, Color.WHITE)
		_check("many at once stay within the limits", [effects.pieces.size() <= effects.MAX_PIECES, effects.lights.size() <= effects.MAX_LIGHTS], [true, true])
	Settings.reset()
	# Enemies without a picture of their own, and ones that turn or are bigger, too.
	for scene in ["riemann_sum", "fork_bomb", "firewall", "brute_force", "race_condition", "exit_condition"]:
		await _fresh_run()
		var effects: Node2D = main.get_node("Effects")
		_add_enemy_scene("res://Scenes/%s.tscn" % scene, Vector2(300, 0)).hit_by(LETHAL, Vector2.RIGHT, Color.WHITE)
		await _physics(3)
		_check("%s falls apart" % scene, effects.pieces.size(), 4)
	_check("light takes a straight line and then a diagonal", main.get_node("Effects").path_to(Vector2.ZERO, Vector2(100, 30)), PackedVector2Array([Vector2.ZERO, Vector2(70, 0), Vector2(100, 30)]))

func _test_boss_falls() -> void:
	for reduced in [false, true]:
		await _fresh_run()
		Settings.change("reduce_motion", reduced)
		var effects: Node2D = main.get_node("Effects")
		var boss := _add_enemy_scene("res://Scenes/worst_case.tscn", Vector2(300, 0))
		boss.is_boss = true
		boss.die()
		_check("a boss falls into more pieces", effects.pieces.size(), 25)
		_check("reduced motion %s: time slows down: %s" % [reduced, not reduced], Engine.time_scale < 0.5, not reduced)
		await get_tree().create_timer(1.0, true, false, true).timeout
		_check("and it's back to normal soon", is_equal_approx(Engine.time_scale, 1.0), true)
	Settings.reset()
	await _fresh_run()
	var boss := _add_enemy_scene("res://Scenes/worst_case.tscn", Vector2(300, 0))
	boss.is_boss = true
	boss.die()
	SceneManager.go_to_menu()
	for i in 3:
		await get_tree().process_frame
	_check("leaving in the middle of it doesn't leave the game slow", is_equal_approx(Engine.time_scale, 1.0), true)

# Difficulty follows the stage clock, so it's the same however strong the player arrives.
func _test_pacing() -> void:
	await _fresh_run()
	var spawner := main.get_node("Spawner")
	_check("each level needs 10 more XP", [player.xp_needed, _xp_after_level_up(), _xp_after_level_up()], [10, 20, 30])

	spawner.kinds = []
	var opening := _spawn_wave(spawner, 0.0)
	for i in 30:
		player.level_up()
	_check("a high level doesn't bring more or tougher enemies", _spawn_wave(spawner, 0.0), opening)
	var ending := _spawn_wave(spawner, 600.0)
	_check("the end of a stage has more, tougher and faster enemies",
		[ending[0] > opening[0] * 4, ending[1] > opening[1], ending[2] > opening[2]], [true, true, true])
	_check("it stops getting harder after that", _spawn_wave(spawner, 6000.0), ending)
	level_up.visible = false
	get_tree().paused = false

	_clear_enemies()
	for i in spawner.max_alive + 20:
		_spawn(Vector2(300, 0))
	spawner._due = 50.0
	spawner._process(0.0)
	_check("no more enemies arrive past the limit", enemies.get_child_count(), spawner.max_alive + 20)

	for size in WINDOW_SIZES:
		await _resize(size)
		_clear_enemies()
		for i in 200:
			spawner._spawn_enemy()
		var half := get_viewport().get_visible_rect().size / 2.0
		var offsets := enemies.get_children().map(func(e: Node2D) -> Vector2: return (e.global_position - player.global_position).abs())
		_check("%s: enemies arrive just out of sight" % size, offsets.all(func(o: Vector2) -> bool:
			return (o.x > half.x + 40 or o.y > half.y + 40) and o.x < half.x + 60 and o.y < half.y + 60), true)
	await _resize(WINDOW_SIZES[0])

	_clear_enemies()
	var near := _spawn(Vector2(500, 0))
	var far := _spawn(Vector2(3000, 0))
	spawner._due = 0.0
	spawner._process(0.0)
	_check("only enemies left far behind are brought back", [near.position.distance_to(player.position), far.position.distance_to(player.position) < 800.0], [500.0, true])

# [how many arrive in 20 seconds, their health, their speed] at a point in the stage.
func _spawn_wave(spawner: Node, at: float) -> Array:
	_clear_enemies()
	spawner._due = 0.0
	spawner.stage_time = at
	for i in 20:
		spawner.stage_time = at
		spawner._process(1.0)
	spawner.stage_time = at
	return [enemies.get_child_count(), enemies.get_child(0).max_health, enemies.get_child(0).speed]

func _clear_enemies() -> void:
	for enemy in enemies.get_children():
		enemy.free()

func _xp_after_level_up() -> int:
	player.level_up()
	return player.xp_needed

func _test_character_upgrades() -> void:
	await _fresh_run()
	player.global_position = Vector2.ZERO
	for id in BlockCatalog.Upgrades.ALL:
		BlockCatalog.apply_grant(id)
	BlockCatalog.apply_grant(&"weights")
	_check("Caching shortens the reload", is_equal_approx(weapon.reload_time(1), 0.9), true)
	_check("Bandwidth raises your speed", is_equal_approx(player.current_speed(), 330.0), true)
	_check("More RAM raises health and heals", [player.current_health, player.max_health], [125, 125])
	player.take_damage(10)
	_check("Regularization softens hits", player.current_health, 116)
	player.gain_xp(4)
	_check("Learning Rate raises XP", player.current_xp, 5)

	player.current_health = 50
	player._process_regen(1.0)
	_check("Data Cleaning speeds up recovery", player.current_health, 53)  # 3% of 125 is 3.75

	_spawn(Vector2(300, 0))
	weapon.execute()
	_check("Sample Size adds a shot", _count_shots(), 2)
	_check("Pipeline adds pierce", projectiles.get_children().map(func(p: Node) -> int: return p.pierce), [1, 1])

	var damages := {}
	for i in 2000:
		var damage := weapon._current_damage()
		damages[damage] = damages.get(damage, 0) + 1
	var amounts := damages.keys()
	amounts.sort()
	_check("two Weights add 40%, and Critical Value doubles it", amounts, [18, 36])
	_check("Critical Value happens about 10% of the time", damages[36] > 120 and damages[36] < 280, true)

	await _fresh_run()
	_check("a new run starts without upgrades", [player.max_health, weapon.reload_time(1), weapon._current_damage()], [100, 1.0, 13])

# A new run with enemies at `offsets` (and `healths`), whose program is just this action.
func _action_scene(type: StringName, offsets: Array, healths: Array = []) -> void:
	await _fresh_run()
	player.global_position = Vector2.ZERO
	for i in offsets.size():
		var enemy := _spawn(offsets[i])
		if i < healths.size():
			enemy.current_health = healths[i]
	var blocks := {&"hat": &"on_fire_tick", &"action": type, &"near": &"find_nearest_enemy", &"at": &"player_position", &"one": &"number"}
	var wires := [[&"hat", &"next", &"action", &"exec"]]
	for row in BlockCatalog.get_spec(type)["rows"]:
		match row["left"].get("kind", -1):
			BlockCatalog.KIND_ENEMY: wires.append([&"near", &"enemy", &"action", row["left"]["name"]])
			BlockCatalog.KIND_POSITION: wires.append([&"at", &"pos", &"action", row["left"]["name"]])
			BlockCatalog.KIND_NUMBER: wires.append([&"one", &"value", &"action", row["left"]["name"]])
	_use_program(blocks, wires)
	weapon.execute()

func _hurt_flags(started_at: Array = []) -> Array:
	var flags: Array = []
	for i in enemies.get_child_count():
		var enemy := enemies.get_child(i)
		flags.append(enemy.current_health < (started_at[i] if i < started_at.size() else enemy.max_health))
	return flags

func _enemy_positions() -> Array:
	return enemies.get_children().map(func(e: Node2D) -> Vector2: return e.global_position)

func _physics(frames: int) -> void:
	for i in frames:
		await get_tree().physics_frame

func _test_timer() -> void:
	await _fresh_run()
	main.run_time = 75.0
	await get_tree().process_frame
	_check("the timer shows minutes and seconds", main.hud.timer.text, "01:15")
	get_tree().paused = true
	var frozen: float = main.run_time
	for i in 5:
		await get_tree().process_frame
	_check("the timer stops while paused", main.run_time, frozen)
	get_tree().paused = false

func _test_loop_caps() -> void:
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

	await _fresh_run()
	_spawn(Vector2(200, 0))
	_use_program({
		&"hat": &"on_fire_tick", &"loop": &"repeat", &"hp": &"player_health_percent",
		&"shoot": &"shoot_toward", &"near": &"find_nearest_enemy",
	}, [
		[&"hat", &"next", &"loop", &"exec"], [&"hp", &"percent", &"loop", &"times"],
		[&"loop", &"body", &"shoot", &"exec"], [&"near", &"enemy", &"shoot", &"target"],
	])
	weapon.execute()
	_check("Repeat stops at the Number cap", projectiles.get_child_count(), BlockCatalog.number_cap)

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
		var timer := (main.hud.timer as Control).get_global_rect()
		_check("%s: timer is top centre" % size, absf(timer.get_center().x - get_viewport().get_visible_rect().get_center().x) <= 1.0 and timer.position.y < 20, true)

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

func _test_saved_options() -> void:
	var save: String = Settings._path
	var other := save.replace(".cfg", "_2.cfg")
	var defaults: Dictionary = Settings._defaults
	var current := func() -> Dictionary:
		var values := {}
		for option in defaults:
			values[option] = Settings.get(option)
		return values
	Settings.use_file(other)
	_check("a missing options file gives the defaults", current.call(), defaults)
	Settings.change("music_volume", 35)
	Settings.use_file(other)
	_check("a change is saved at once", Settings.music_volume, 35)

	# Every option, changed to something that isn't its default.
	var different := {
		"master_volume": 40, "music_volume": 0, "effects_volume": 75,
		"fullscreen": true, "vsync": false, "max_fps": 144,
		"color_filter": "tritanopia", "color_filter_strength": 60,
		"text_size": 115,
		"reduce_flashing": true, "reduce_motion": true,
		"pause_in_background": true,
	}
	_check("every option is tested here", different.keys().all(func(o: String) -> bool: return o in defaults) and different.size() == defaults.size(), true)
	for option in different:
		Settings.change(option, different[option])
	Settings.use_file(save)
	_check("another file has its own options", current.call(), defaults)
	Settings.use_file(other)
	_check("options are kept between sessions", current.call(), different)

	# The music and effects buses may not exist yet, so add what's missing for this test.
	var added: Array[StringName] = []
	for bus: StringName in [&"Music", &"SFX"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
			added.append(bus)
	Settings.change("music_volume", 50)
	for volume in [[&"Master", 40], [&"Music", 50], [&"SFX", 75]]:
		var db := AudioServer.get_bus_volume_db(AudioServer.get_bus_index(volume[0]))
		_check("volume reaches the %s bus" % volume[0], absf(db - linear_to_db(pow(volume[1] / 100.0, 2))) < 0.01, true)
	for bus in added:
		AudioServer.remove_bus(AudioServer.get_bus_index(bus))
	var master := AudioServer.get_bus_index(&"Master")
	Settings.change("master_volume", 0)
	_check("no volume is silent", AudioServer.is_bus_mute(master), true)
	_check("the frame rate limit applies", Engine.max_fps, 144)

	Settings.reset()
	_check("reset restores everything", [current.call(), AudioServer.is_bus_mute(master), Engine.max_fps], [defaults, false, 0])
	Settings.use_file(other)
	_check("the reset is kept", current.call(), defaults)

	var broken_files := ["not an options file [", "[options]\nmaster_volume=101\nmusic_volume=-1"]
	for option in defaults:
		for wrong in ["\"loud\"", "-5", "2.5", "[]", "null"]:
			broken_files.append("[options]\n%s=%s" % [option, wrong])
	for broken in broken_files:
		_use_options_file(other, broken)
		_check("a damaged options file gives the defaults (%s)" % broken.replace("\n", " "), current.call(), defaults)
	_use_options_file(other, "[options]\nmusic_volume=30\nmax_fps=1\n")
	_check("one bad option doesn't lose the others", [Settings.music_volume, Settings.max_fps], [30, 0])
	DirAccess.remove_absolute(other)
	Settings.use_file(save)

func _use_options_file(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	Settings.use_file(path)

func _test_options_menu() -> void:
	if FileAccess.file_exists(Settings._path):  # left by an earlier test
		DirAccess.remove_absolute(Settings._path)
	SceneManager.go_to_menu()
	for i in 3:
		await get_tree().process_frame
	var menu := get_tree().current_scene
	_check("the keyboard starts on Play", menu.play_button.has_focus(), true)
	await _press(KEY_RIGHT)
	await _press(KEY_ENTER)
	var options: Control = menu.get_child(-1)
	_check("Options opens with the keyboard", options.get_script() == menu.OptionsMenu, true)
	_check("opening the menu changes nothing", FileAccess.file_exists(Settings._path), false)
	_check("its text stays sharp when scaled", options.texture_filter, CanvasItem.TEXTURE_FILTER_LINEAR)
	for text_size in [100, 130]:
		Settings.change("text_size", text_size)
		for size in WINDOW_SIZES:
			await _resize(size)
			for tab in options.tabs.get_tab_count():
				options.tabs.current_tab = tab
				await get_tree().process_frame
				_check_centred("%s: options tab %d, text %d%%" % [size, tab, text_size], options.content)
	Settings.reset()
	await _resize(WINDOW_SIZES[0])

	# Tab goes round inside the options, never to the menu behind them.
	var strayed := false
	for backwards in [false, true]:
		for tab in options.tabs.get_tab_count():
			options.tabs.current_tab = tab
			await get_tree().process_frame
			options.tabs.get_tab_bar().grab_focus()
			for i in 20:
				await _press(KEY_TAB, backwards)
				strayed = strayed or not options.is_ancestor_of(get_viewport().gui_get_focus_owner())
	_check("Tab stays in the options", strayed, false)

	# Every control on every tab can be reached and used without a mouse.
	options.tabs.current_tab = 0
	await get_tree().process_frame
	options.tabs.get_tab_bar().grab_focus()
	for tab in options.tabs.get_tab_count():
		var reached := {}
		for i in 10:
			await _press(KEY_DOWN)
			reached[get_viewport().gui_get_focus_owner()] = true
			if tab == 3:  # the only tab with two controls in a row
				for side in [KEY_RIGHT, KEY_LEFT]:
					await _press(side)
					reached[get_viewport().gui_get_focus_owner()] = true
		var wanted: Array = options.tabs.get_tab_control(tab).find_children("*", "", true, false).filter(func(c: Node) -> bool:
			return c is Control and c.focus_mode == Control.FOCUS_ALL)
		_check("tab %d: the keyboard reaches everything" % tab, wanted.filter(func(c: Control) -> bool: return not reached.has(c)), [])
		_check("tab %d: it reaches the buttons below" % tab, reached.has(options._back), true)
		options.tabs.get_tab_bar().grab_focus()
		await _press(KEY_RIGHT)

	Settings.reset()
	options.inputs["master_volume"].value = 55
	_check("a slider changes its option", Settings.master_volume, 55)
	options.inputs["vsync"].button_pressed = false
	_check("a switch changes its option", Settings.vsync, false)
	for i in 4:
		options.inputs["max_fps"].item_selected.emit(i)
		_check("frame rate %d is what it says" % i, options.inputs["max_fps"].get_item_text(i), str(Settings.max_fps))

	options.reset_button.pressed.emit()
	_check("one press doesn't reset", Settings.master_volume, 55)
	options.reset_button.pressed.emit()
	_check("a second press does, and the menu shows it", [Settings.master_volume, options.inputs["master_volume"].value,
		options.inputs["vsync"].button_pressed, options.inputs["max_fps"].text], [100, 100.0, true, "No limit"])

	await _press(KEY_ESCAPE)
	_check("Esc closes the options, back to the button", [is_instance_valid(options), menu.options_button.is_visible_in_tree(), menu.options_button.has_focus()], [false, true, true])

func _test_options_from_pause() -> void:
	await _fresh_run()
	await _press(KEY_ESCAPE)
	pause_menu.options_button.pressed.emit()
	var options: Control = pause_menu.get_child(-1)
	await _press(KEY_B)
	_check("B does nothing over the options", editor.visible, false)
	await _press(KEY_ESCAPE)
	_check("Esc goes back to the pause menu", [is_instance_valid(options), pause_menu.visible, get_tree().paused], [false, true, true])
	await _press(KEY_ESCAPE)
	_check("Esc again resumes", [pause_menu.visible, get_tree().paused], [false, false])

	# The end screen can arrive while the options are open.
	pause_menu.toggle()
	pause_menu.options_button.pressed.emit()
	options = pause_menu.get_child(-1)
	main._close_overlays()
	_check("options hide with the pause menu", options.is_visible_in_tree(), false)
	await _press(KEY_ESCAPE)
	_check("pausing afterwards shows the pause menu, not the options", [pause_menu.visible, is_instance_valid(options)], [true, false])
	pause_menu.toggle()

	pause_menu.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check("switching windows doesn't pause by default", pause_menu.visible, false)
	Settings.change("pause_in_background", true)
	pause_menu.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check("switching windows pauses if asked to", [pause_menu.visible, get_tree().paused], [true, true])
	pause_menu.toggle()
	editor.open()
	pause_menu.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check("but not over the editor", pause_menu.visible, false)
	editor._close()
	Settings.reset()

func _test_color_filter() -> void:
	_check("no color filter by default", Settings._filter_layer.visible, false)
	for i in 3:
		Settings.change("color_filter", ["protanopia", "deuteranopia", "tritanopia"][i])
		_check("filter %d is on, above popups" % i, [Settings._filter_layer.visible, Settings._filter_layer.layer > 1024,
			Settings._filter_material.get_shader_parameter("mode")], [true, true, i + 1])
	_check("the filter lets clicks through", Settings._filter_layer.get_child(0).mouse_filter, Control.MOUSE_FILTER_IGNORE)

	SceneManager.go_to_menu()
	for i in 3:
		await get_tree().process_frame
	get_tree().current_scene.options_button.pressed.emit()
	var options: Control = get_tree().current_scene.get_child(-1)
	_check("the menu shows the filter in use", options.inputs["color_filter"].text, "Blue (tritanopia)")
	options.inputs["color_filter_strength"].value = 70
	_check("its strength can change", Settings._filter_material.get_shader_parameter("strength"), 0.7)
	options.inputs["color_filter"].item_selected.emit(0)
	_check("without a filter its strength can't", [Settings._filter_layer.visible, options.inputs["color_filter_strength"].editable], [false, false])
	Settings.reset()

func _test_changing_keys() -> void:
	await _fresh_run()
	pause_menu.toggle()
	pause_menu.options_button.pressed.emit()
	var options: Control = pause_menu.get_child(-1)
	options.tabs.current_tab = 3
	options.key_buttons[&"toggle_block_editor"][0].pressed.emit()
	await _press(KEY_ESCAPE)
	_check("Esc only cancels choosing a key", [is_instance_valid(options), Settings.keys[&"toggle_block_editor"]], [true, [KEY_B, KEY_NONE]])
	options.key_buttons[&"toggle_block_editor"][0].pressed.emit()
	await _press(KEY_ENTER)
	_check("even Enter can be chosen", [Settings.keys[&"toggle_block_editor"][0], options._waiting_for_key], [KEY_ENTER, []])
	options.key_buttons[&"toggle_block_editor"][0].pressed.emit()
	await _press(KEY_W)
	_check("a key in use swaps", [Settings.keys[&"toggle_block_editor"], Settings.keys[&"move_up"]], [[KEY_W, KEY_NONE], [KEY_ENTER, KEY_UP]])
	_check("the menu says so", options._key_message.text, "W was used for \"Move up\", which is now Enter.")
	options.key_buttons[&"toggle_block_editor"][1].pressed.emit()
	await _press(KEY_ALT)
	_check("Alt isn't taken, so Alt+Tab can't be", options._waiting_for_key, [&"toggle_block_editor", 1])
	await _press(KEY_S)
	_check("an empty slot takes a key over", options._key_message.text, "S was used for \"Move down\" and moved here.")
	Settings.reset()
	Settings.keys[&"move_down"] = [KEY_S, KEY_NONE]
	_check("an action's only key can't be moved into an empty slot",
		[Settings.change_key(&"toggle_block_editor", 1, KEY_S), Settings.keys[&"move_down"][0]], [false, KEY_S])
	_check("but it can move within the action", [Settings.change_key(&"move_down", 1, KEY_S), Settings.keys[&"move_down"]], [true, [KEY_NONE, KEY_S]])
	Settings.reset()
	_check("Esc always pauses", [Settings.change_key(&"pause", 0, KEY_F), Settings.change_key(&"move_up", 0, KEY_ESCAPE)], [false, false])
	Settings.change_key(&"toggle_block_editor", 0, KEY_E)
	options.close()
	pause_menu.toggle()
	await get_tree().process_frame
	for key in [KEY_TAB, KEY_DOWN, KEY_ENTER]:
		Settings.change_key(&"pause", 1, key)
		await _press(key)
		_check("%s can pause" % OS.get_keycode_string(key), pause_menu.visible, true)
		await _press(key)
		_check("%s can resume" % OS.get_keycode_string(key), pause_menu.visible, false)
	await _press(KEY_B)
	_check("the old key does nothing", editor.visible, false)
	await _press(KEY_E)
	_check("the new key works", editor.visible, true)
	editor._close()
	Settings.reset()
	await _press(KEY_B)
	_check("reset brings the old key back", editor.visible, true)
	editor._close()

func _test_shown_keys() -> void:
	await _fresh_run()
	var shown := func() -> Array: return pause_menu._key_labels.map(func(l: Label) -> String: return l.text)
	_check("the pause menu shows the keys", shown.call(), ["W A S D", "B", "Esc"])
	Settings.change_key(&"toggle_block_editor", 0, KEY_E)
	Settings.change_key(&"move_up", 0, KEY_R)
	_check("and the player's own keys once changed", shown.call(), ["R A S D", "E", "Esc"])
	Settings.reset()

	# Tab goes round inside the options here too.
	pause_menu.toggle()
	pause_menu.options_button.pressed.emit()
	var options: Control = pause_menu._options
	await get_tree().process_frame
	var strayed := false
	for i in 20:
		await _press(KEY_TAB, i >= 10)
		strayed = strayed or not options.is_ancestor_of(get_viewport().gui_get_focus_owner())
	_check("Tab stays in the options over the pause menu", strayed, false)
	options.close()
	pause_menu.toggle()

func _test_saved_keys() -> void:
	var save: String = Settings._path
	var other := save.replace(".cfg", "_2.cfg")
	var defaults: Dictionary = Settings._default_keys
	Settings.use_file(other)
	_check("the default keys are the project's", [Settings.keys, defaults[&"move_up"]], [defaults, [KEY_W, KEY_UP]])
	Settings.change_key(&"toggle_block_editor", 0, KEY_E)
	Settings.use_file(save)
	_check("another file has its own keys", Settings.keys, defaults)
	Settings.use_file(other)
	_check("keys are kept between sessions", Settings.keys[&"toggle_block_editor"], [KEY_E, KEY_NONE])
	for broken in ["move_up=5", "pause=[]", "move_up=[0, 0]", "move_up=[83, 0]", "pause=[80, 0]", "move_up=[\"W\", 0]", "move_up=[-3, 0]"]:
		_use_options_file(other, "[keys]\n" + broken)
		_check("damaged keys give the defaults (%s)" % broken, Settings.keys, defaults)
	DirAccess.remove_absolute(other)
	Settings.use_file(save)

func _test_larger_text() -> void:
	for text_size in [115, 130]:
		await _fresh_run()
		var goal_top: float = main.hud.goal.offset_top
		Settings.change("text_size", text_size)
		_check("%d%%: a size set in a scene grows" % text_size, main.hud.timer.get_theme_font_size("font_size"), roundi(22 * text_size / 100.0))
		_check("%d%%: the usual size grows" % text_size, editor._status.get_theme_font_size("font_size"), roundi(16 * text_size / 100.0))
		await get_tree().process_frame
		_check("%d%%: the goal stays under the timer" % text_size, main.hud.goal.offset_top > goal_top, true)
		main.hud.show_boss(_add_enemy_scene("res://Scenes/infinite_loop.tscn", Vector2(400, 0)), "Boss")
		main.hud.show_banner("Title", "Hint")
		await get_tree().process_frame
		_check("%d%%: the banner is clear of the boss bar" % text_size,
			main.hud.banner.get_global_rect().intersects(main.hud.boss_bar.get_global_rect()), false)
		editor.open()
		await _resize(WINDOW_SIZES[0])
		_check("%d%%: the editor's toolbar fits" % text_size, _on_screen(editor.graph.get_parent()), true)
		editor._close()
		pause_menu.toggle()
		await get_tree().process_frame
		_check_centred("%d%%: pause menu" % text_size, pause_menu.get_node("Buttons"))
		_check("%d%%: the hero sits in its middle" % text_size, absf(pause_menu._hero.position.x - pause_menu.get_node("Buttons").size.x / 2.0) < 1.0, true)
		pause_menu.toggle()
		var late := Label.new()
		late.add_theme_font_size_override("font_size", 20)
		main.add_child(late)
		_check("%d%%: text added later is larger too" % text_size, late.get_theme_font_size("font_size"), text_size / 5)
		await _check_cards_fit("%d%%" % text_size)
		var pretrained: Script = load("res://Scripts/pretrained.gd")
		for stage in [1, 2, 3]:
			level_up.show_choices(pretrained.cards(stage), pretrained.heading(stage))
			await _resize(WINDOW_SIZES[0])
			_check("%d%%: the models for stage %d are on screen" % [text_size, stage + 1], _on_screen(level_up.get_node("Panel/Content")), true)
		level_up.hide()
		get_tree().paused = false

		# The longest end screen there is: a win with an unlock and the three longest lessons.
		var longest: Array = BlockLessons.LESSONS.keys()
		longest.sort_custom(func(a: StringName, b: StringName) -> bool: return BlockLessons.LESSONS[a][1].length() > BlockLessons.LESSONS[b][1].length())
		BlockCatalog.reset()
		for type in longest.slice(0, 3):
			BlockCatalog.apply_grant(type)
		main.end_screen.show_result(true, main.stage.data, 600, 999, 30, 1, true)
		await _resize(WINDOW_SIZES[0])
		_check_centred("%d%%: end screen" % text_size, main.end_screen.content)

		await _open_stages()
		var select := get_tree().current_scene
		_check("%d%%: every stage is on screen" % text_size, _on_screen(select.content), true)
		_check("%d%%: the text fits on every stage card" % text_size, select.cards.all(func(c: Button) -> bool:
			return c.get_child(0).get_combined_minimum_size().y <= c.size.y), true)
		Settings.reset()
		_check("%d%%: and back to normal" % text_size, select.cards[0].get_theme_font_size("font_size"), 16)

func _test_reduced_flashing() -> void:
	# What an effect draws can't be read back headless, so this only makes sure it runs both ways.
	for reduced in [false, true]:
		await _fresh_run()
		Settings.change("reduce_flashing", reduced)
		weapon._flash_circle(Vector2.ZERO, 50.0)
		weapon._flash_line([Vector2.ZERO, Vector2(50, 0)], Color.WHITE)
		var wall := _add_enemy_scene("res://Scenes/firewall.tscn", Vector2(200, 0))
		wall._flash = 0.1
		await _physics(3)
		_check("effects show with reduced flashing %s" % reduced, projectiles.get_child_count(), 2)
	Settings.reset()

func _test_reduced_motion() -> void:
	for reduced in [false, true]:
		await _fresh_run()
		Settings.change("reduce_motion", reduced)
		var enemy := _spawn(Vector2(300, 0))
		var from := enemy.global_position.x
		var enemy_look: Sprite2D = enemy.find_children("*", "Sprite2D", true, false)[0]
		var hero: Node2D = player.get_children().filter(func(c: Node) -> bool: return c.get_script() == pause_menu.HeroLook)[0]
		var shot: Node2D = load("res://Scripts/enemy_shot.gd").new()
		shot.position = player.global_position + Vector2(500, 0)
		projectiles.add_child(shot)
		var moved := { "enemy": false, "hero": false, "shot": false }
		Input.action_press("move_left")
		for i in 40:
			await get_tree().process_frame
			await get_tree().physics_frame
			moved["enemy"] = moved["enemy"] or enemy_look.offset.y != 0.0
			moved["hero"] = moved["hero"] or hero._top.rotation != 0.0
			moved["shot"] = moved["shot"] or shot.rotation != 0.0
		Input.action_release("move_left")
		_check("with reduced motion %s, things move for show: %s" % [reduced, not reduced], moved.values(), [not reduced, not reduced, not reduced])
		_check("and the enemy still walks", enemy.global_position.x < from, true)
	Settings.reset()

func _test_death() -> void:
	await _fresh_run()
	player.take_damage(LETHAL)
	player.gain_xp(10)
	player.add_overheal(50)
	_check("no level-up after death", player.current_level, 1)
	_check("no healing after death", player.current_health, 0)
	await get_tree().create_timer(1.3).timeout
	var end: CanvasLayer = main.end_screen
	_check("dying shows the end screen", [end.visible, get_tree().paused, _end_text().contains("Program stopped")], [true, true, true])
	SceneManager.go_to_menu()
	for i in 3:
		await get_tree().process_frame
	_check("the menu isn't paused", [get_tree().current_scene.name, get_tree().paused], [&"MainMenu", false])

	await _fresh_run()
	player.take_damage(LETHAL)
	level_up.show_choices(BlockCatalog.get_random_grants(3))  # open when the end screen arrives
	await get_tree().create_timer(1.3).timeout
	_check("the end screen replaces other menus", [main.end_screen.visible, level_up.visible], [true, false])
	_end_button("Try Again").pressed.emit()
	for i in 3:
		await get_tree().process_frame
	_check("Try Again starts a new run", [get_tree().current_scene.name, get_tree().paused], [&"MainScene", false])

# Goal, warning, boss, win: for each kind of goal.
func _test_stage() -> void:
	await _fresh_run()
	var stage := main.get_node("Stage")
	var spawner := main.get_node("Spawner")
	for goal in stage.Stages.ALL.filter(func(s: Dictionary) -> bool: return s.has("goal")):
		_check("%s: a known goal, and a lesson" % goal["title"], [goal["goal"] in ["time", "kills", "levels", "puzzle"], goal["boss"]["lesson"] != ""], [true, true])

	stage.data = stage.data.duplicate()
	for goal in [["kills", 5], ["levels", 2], ["time", 90]]:
		stage.data["goal"] = goal[0]
		stage.data["amount"] = goal[1]
		stage.state = stage.State.GOAL
		await get_tree().process_frame
		_check("%s goal: starts unmet" % goal[0], stage.state, stage.State.GOAL)
		_check("%s goal: shown on screen" % goal[0], main.hud.goal.text, {
			"kills": "Kills until Infinite Loop: 0 / 5", "levels": "Levels until Infinite Loop: 0 / 2",
			"time": "Infinite Loop arrives in 01:30"}[goal[0]])
		match goal[0]:
			"kills": player.kill_count = 5
			"levels": player.current_level = 3
			"time": spawner.stage_time = 90.0
		await get_tree().process_frame
		await get_tree().process_frame
		_check("%s goal: meeting it brings the warning" % goal[0], [stage.state, main.hud.banner.visible, main.hud.goal.text], [stage.State.WARNING, true, ""])

	stage._process(10.0)
	var boss: Node2D = enemies.get_children().back()
	await get_tree().process_frame
	_check("the boss follows the warning", [stage.state, boss.is_boss, boss.current_health, main.hud.boss_bar.visible], [stage.State.BOSS, true, stage.data["boss"]["health"], true])
	_check("fewer other enemies during the boss", spawner.crowd < 1.0, true)

	# The player's own tools mustn't trivialise a boss.
	boss.global_position = player.global_position + Vector2(100, 0)
	boss.current_health = 200
	weapon.op_prune()
	weapon.op_sleep(boss)
	weapon.op_group_by()
	_check("bosses can't be pruned, frozen or pushed", [boss.current_health, boss._sleep_time, boss._push], [200, 0.0, Vector2.ZERO])
	await get_tree().process_frame
	_check("the boss bar follows its health", main.hud.boss_bar.get_node("Health").value, 200.0)
	boss.global_position = player.global_position + Vector2(80, 0)
	weapon.op_breakpoint()
	await _physics(3)
	_check("a Breakpoint reaches a boss touching the player", boss.current_health < 200, true)

	BlockCatalog.apply_grant(&"train")
	player.current_xp = player.xp_needed - 1  # the kill also levels up
	boss._break_loop()
	boss.take_damage(LETHAL)
	_check("winning isn't interrupted by a level-up", [stage.state, level_up.visible, get_tree().paused], [stage.State.CLEARED, false, false])
	player.take_damage(LETHAL)
	await get_tree().create_timer(1.8).timeout
	_check("beating the boss wins the run", _end_text().contains("Stage complete!") and _end_text().contains("You beat Infinite Loop"), true)
	_check("the win screen teaches the boss's idea", _end_text().contains(stage.data["boss"]["lesson"]), true)
	_check("the win screen explains blocks from the run", _end_text().contains(BlockCatalog.BlockLessons.lesson_of(&"train")), true)
	_check("winning unlocks the next stage", [_end_text().contains("New stage unlocked: Algorithms"), Progress.unlocked], [true, 2])
	for size in WINDOW_SIZES:
		await _resize(size)
		_check("%s: the whole end screen is on screen" % size, _on_screen(main.end_screen.content), true)
		_check_centred("%s: end screen" % size, main.end_screen.content)
		for part in [main.hud.boss_bar, main.hud.banner]:
			part.visible = true
			main.hud._banner_left = 5.0
			await get_tree().process_frame
			_check("%s: %s is on screen, top centre" % [size, part.name], _on_screen(part)
				and absf(part.get_global_rect().get_center().x - get_viewport().get_visible_rect().get_center().x) <= 1.0, true)
	await _resize(WINDOW_SIZES[0])

func _test_new_enemies() -> void:
	await _fresh_run()
	player.global_position = Vector2.ZERO
	var spawner := main.get_node("Spawner")
	var kinds: Array = main.stage.data["enemies"]
	_check("every kind has a scene, a hint and leaves room for the basic enemy", [
		kinds.all(func(k: Dictionary) -> bool: return ResourceLoader.exists(k["scene"]) and k["hint"] != ""),
		kinds.reduce(func(sum: float, k: Dictionary) -> float: return sum + k["share"], 0.0) < 0.6], [true, true])
	for i in 100:
		spawner._spawn_enemy()
	_check("new kinds wait for their time", enemies.get_children().all(func(e: Node) -> bool: return e.scene_file_path == ENEMY.resource_path), true)
	spawner.stage_time = 500.0  # before the boss
	for i in 200:
		spawner._spawn_enemy()
	for kind in kinds:
		_check("%s joins in" % kind["name"], enemies.get_children().any(func(e: Node) -> bool: return e.scene_file_path == kind["scene"]), true)
	await get_tree().process_frame
	_check("a new kind is introduced", [main.hud.banner.visible, main.hud.banner.get_node("Title").text.begins_with("New: ")], [true, true])

	_clear_enemies()
	spawner.kinds = [kinds[0].merged({ "share": 1.0 }, true)]
	spawner._due = kinds[0]["cost"] * 5.0
	spawner._process(0.0)
	_check("special enemies take the place of several basic ones", enemies.get_child_count(), 5)

	_clear_enemies()
	spawner.kinds = kinds.filter(func(k: Dictionary) -> bool: return k.has("pair")).map(func(k: Dictionary) -> Dictionary: return k.merged({ "share": 1.0 }, true))
	spawner._spawn_enemy()
	var pair := _enemy_positions()
	_check("Race Conditions come in pairs from opposite sides", [pair.size(), pair[0].is_equal_approx(-pair[1])], [2, true])

	# 1 -> 2 -> 4, then it ends.
	_clear_enemies()
	_add_enemy_scene("res://Scenes/fork_bomb.tscn", Vector2(300, 0))
	var counts: Array = []
	for i in 3:
		for enemy in enemies.get_children():
			enemy.take_damage(LETHAL)
		await get_tree().process_frame
		await get_tree().process_frame
		counts.append(enemies.get_child_count())
	_check("a Fork Bomb splits twice", counts, [2, 4, 0])
	_check("every copy counts as a kill", player.kill_count, 7)
	level_up.visible = false
	get_tree().paused = false

	# Shots along each side of a Firewall that faces the player, to its left.
	for shot in [["front", Vector2.RIGHT, false], ["back", Vector2.LEFT, true], ["side", Vector2.UP, true]]:
		_clear_enemies()
		var wall := _add_enemy_scene("res://Scenes/firewall.tscn", Vector2(300, 0))
		var arrow := weapon.spawn_shot(Vector2(300, 0) - shot[1] * 30.0, shot[1], 13)
		arrow._on_body_entered(wall)
		_check("Firewall: a shot from the %s %s" % [shot[0], "hurts" if shot[2] else "is blocked"], wall.current_health < wall.max_health, shot[2])
	var wall := enemies.get_child(0)
	wall.current_health = wall.max_health
	weapon.explode(wall.global_position, 50.0, 13)
	_check("Firewall: explosions get through", wall.current_health < wall.max_health, true)
	player.global_position = Vector2(300, -400)
	await _physics(10)
	_check("Firewall: turns slowly", absf(wall.facing.angle_to(Vector2.LEFT)) < 0.3 and wall.facing != Vector2.LEFT, true)

func _test_infinite_loop() -> void:
	await _fresh_run()
	player.global_position = Vector2.ZERO
	player.max_health = 100000
	player.current_health = 100000
	var boss: Node2D = load("res://Scenes/infinite_loop.tscn").instantiate()
	boss.make_boss(1000, 3.0)
	boss.position = Vector2(250, 0)
	enemies.add_child(boss)
	await _physics(2)
	boss.set_physics_process(false)  # step it by hand from here
	_check("Infinite Loop: starts looping once it's close", [boss.loops, boss._exit], [1, null])

	boss.take_damage(300)
	_run_boss(boss, 11.5)
	_check("Infinite Loop: the exit has opened", is_instance_valid(boss._exit), true)
	_check("Infinite Loop: the damage shows for now", boss.current_health, 700)
	_run_boss(boss, 0.6)
	_check("Infinite Loop: heals at the end of the loop", [boss.current_health, boss.loops], [1000, 2])
	_check("Infinite Loop: the exit closes with it", boss._exit, null)
	boss.take_damage(LETHAL)
	_check("Infinite Loop: can't be finished off while looping", [boss.current_health, boss._dead], [1, false])

	# Breaking it with nothing but the starting weapon.
	_run_boss(boss, 12.0)
	boss.take_damage(400)
	_run_boss(boss, 4.0)
	var kills: int = player.kill_count
	player.global_position = boss._exit.global_position + boss.global_position.direction_to(boss._exit.global_position) * 60.0
	_check("the exit is what the weapon aims at from its side", weapon.op_find_nearest_enemy(), boss._exit)
	var exit: Node2D = boss._exit
	for i in 4:
		weapon.execute()
		await _physics(25)
	_check("ordinary shots break the loop", [is_instance_valid(exit), boss.broken_left > 0.0], [false, true])
	_check("the exit isn't counted as a kill", player.kill_count, kills)
	var before: int = boss.current_health
	boss.take_damage(100)
	_check("a broken loop takes extra damage", boss.current_health, before - 150)
	_run_boss(boss, 9.0)
	_check("a broken loop starts again", [boss.broken_left <= 0.0, boss._loop_start_health < 700], [true, true])
	_run_boss(boss, 12.0)
	_check("damage from a broken loop sticks", boss.current_health < 700, true)
	boss._break_loop()
	boss.take_damage(LETHAL)
	_check("a broken loop can be finished off", player.kill_count, kills + 1)

	# Its shots.
	await _fresh_run()
	var shot: Node2D = load("res://Scripts/enemy_shot.gd").new()
	shot.position = player.global_position + Vector2(60, 0)
	shot.velocity = Vector2.LEFT * 170.0
	projectiles.add_child(shot)
	await _physics(25)
	_check("boss shots hurt once", [player.current_health, is_instance_valid(shot)], [90, false])

func _run_boss(boss: Node2D, seconds: float) -> void:
	for i in roundi(seconds * 20.0):
		if boss.broken_left > 0.0:
			boss.broken_left -= 0.05
			if boss.broken_left <= 0.0:
				boss._begin_loop()
		else:
			boss._run_loop(0.05)

func _test_stage_select() -> void:
	var save: String = Progress._path
	var other := save.replace(".cfg", "_2.cfg")
	Progress.use_file(other)
	_check("a new player has one stage", Progress.unlocked, 1)
	await _open_stages()
	var select := get_tree().current_scene
	_check("only the first stage can be played", select.cards.map(func(c: Button) -> bool: return not c.disabled), [true, false, false, false, false, false, false, false])
	SceneManager.stage_index = 0
	for size in WINDOW_SIZES:
		await _resize(size)
		_check("%s: every stage is on screen" % size, _on_screen(select.content), true)
		_check_centred("%s: stage selection" % size, select.content)
	await _resize(WINDOW_SIZES[0])
	_check("the text fits on every stage card", select.cards.all(func(c: Button) -> bool:
		return c.get_child(0).get_combined_minimum_size().y <= c.size.y), true)

	_check("unlocking is news only once", [Progress.unlock(1), Progress.unlock(1), Progress.unlock(0)], [true, false, false])
	_check("the last stage unlocks nothing further", Progress.unlock(8), false)
	Progress.unlocked = 1
	Progress.use_file(other)
	_check("unlocks are kept between sessions", Progress.unlocked, 2)
	await _open_stages()
	_check("an unlocked stage can be started", get_tree().current_scene.cards[1].disabled, false)
	var orphans := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	for i in 4:
		get_tree().current_scene.cards[i % 2].grab_focus()
		await get_tree().process_frame
	_check("moving between stages leaves nothing behind", Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) <= orphans, true)
	Progress.unlocked = 5
	await _open_stages()
	_check("an unlocked stage that isn't built can't be started", get_tree().current_scene.cards[4].disabled, true)
	for broken in ["not a save file [", "[stages]\nunlocked=\"lots\"", "[stages]\nunlocked=99"]:
		var file := FileAccess.open(other, FileAccess.WRITE)
		file.store_string(broken)
		file.close()
		Progress.use_file(other)
		_check("a damaged save doesn't break anything (%s)" % broken.replace("\n", " "), Progress.unlocked >= 1 and Progress.unlocked <= 8, true)
	DirAccess.remove_absolute(other)
	Progress.use_file(save)

	await _open_stages()
	get_tree().current_scene.cards[0].pressed.emit()
	for i in 3:
		await get_tree().process_frame
	_check("choosing a stage starts it", [get_tree().current_scene.name, get_tree().current_scene.stage.data["title"]], [&"MainScene", "Coding"])

func _test_sound_limits() -> void:
	await _fresh_run()
	_check("the options menu can find the volume buses", [&"Master", &"Music", &"SFX"].map(AudioServer.get_bus_index), [0, 1, 2])
	_check("every action makes a sound", _actions_without_sound(), [])
	_check("every sound has a file", _missing_sound_files(), [])
	var game_sounds: Script = load("res://Scripts/game_sounds.gd")
	var bosses: Array = main.stage.Stages.ALL.filter(func(stage: Dictionary) -> bool: return stage.has("boss"))
	_check("every boss has its music", bosses.all(func(stage: Dictionary) -> bool:
		return game_sounds.BOSS_MUSIC.has(stage["boss"]["name"])), true)

	_silent_sounds()
	for i in 100:
		Sound.play(&"kill")
	_check("kills at the same moment make one sound", Sound.count_playing(&"kill"), 1)
	for i in 10:
		await get_tree().create_timer(0.05).timeout
		Sound.play(&"kill")
	_check("a crowd's kills stay under the limit", Sound.count_playing(&"kill"), Sound.EFFECTS[&"kill"][0])

	# Fill every voice, then get hurt.
	_silent_sounds()
	for sound in Sound.EFFECTS:
		if not Sound.EFFECTS[sound][2]:
			Sound.play(sound)
	_check("all voices can be busy", Sound._playing().size(), Sound.VOICES)
	Sound.play(&"hurt")
	_check("important sounds are heard anyway", Sound.count_playing(&"hurt"), 1)
	Sound.play(&"click")
	_check("ordinary sounds wait for a voice", Sound.count_playing(&"click"), 0)

	_silent_sounds()
	Sound.play(&"hurt")
	Sound.play(&"kill")
	var volumes := Sound._playing().map(func(voice: AudioStreamPlayer) -> float: return voice.volume_db)
	_check("ordinary sounds are quieter during important ones", volumes, [0.0, Sound.BACKGROUND_DB])

func _test_run_sounds() -> void:
	await _fresh_run()
	_check("the stage has its music", Sound.music, &"stage")
	_silent_sounds()
	weapon.execute()
	_check("no shot sound without a target", _heard(), [])
	var enemy := _spawn(Vector2(200, 0))
	weapon.execute()
	_check("a shot is heard", _heard(), ["shoot"])
	enemy.take_damage(LETHAL)
	_check("so is a kill", _heard(), ["shoot", "kill"])
	player.take_damage(10)
	player.raise_shield()
	player.take_damage(10)
	_check("getting hurt and the shield", _heard(), ["shoot", "kill", "hurt", "shield_up", "shield_break"])

	# A program's actions are heard in order; threads are heard together.
	_silent_sounds()
	_use_program({&"hat": &"on_fire_tick", &"one": &"overclock", &"two": &"train", &"three": &"heal_self"}, [
		[&"hat", &"next", &"one", &"exec"], [&"one", &"next", &"two", &"exec"], [&"hat", &"next", &"three", &"exec"]])
	weapon.execute()
	_check("threads are heard together", _heard(), ["speed_up", "heal"])
	await get_tree().create_timer(0.2).timeout
	_check("the next action is heard after them", _heard(), ["speed_up", "heal", "power_up"])

	await _fresh_run()
	_silent_sounds()
	var fork := _add_enemy_scene("res://Scenes/fork_bomb.tscn", player.global_position + Vector2(200, 0))
	fork.take_damage(LETHAL)
	_check("a Fork Bomb splits instead of just dying", _heard().has("split") and not _heard().has("kill"), true)
	weapon.op_breakpoint()
	_check("a mine is heard being set", _heard().has("mine_set"), true)
	await get_tree().process_frame
	_spawn(Vector2(20, 0))
	await _physics(3)
	_check("and going off", _heard().has("blast"), true)

	_silent_sounds()
	player.take_damage(LETHAL)
	main.stage.cleared.emit()
	_check("losing is heard, and only that", [_heard().has("lose"), _heard().has("boss_down"), Sound.music], [true, false, &""])
	SceneManager.go_to_menu()
	for i in 3:
		await get_tree().process_frame
	_check("the menu has its music", Sound.music, &"menu")
	_silent_sounds()
	get_tree().current_scene.play_button.pressed.emit()
	_check("menu buttons click", _heard(), ["click"])
	for i in 3:
		await get_tree().process_frame

func _test_boss_sounds() -> void:
	await _fresh_run()
	_silent_sounds()
	main.stage.boss_warning.emit()
	_check("the music stops for the warning", [_heard(), Sound.music], [["boss_warning"], &""])
	main.stage._send_boss()
	var boss: Node2D = enemies.get_children().back()
	boss.set_physics_process(false)
	_check("the boss has its own music", [_heard().has("boss_arrive"), Sound.music], [true, &"boss"])
	_silent_sounds()
	boss._begin_loop()
	_run_boss(boss, 4.7)
	_check("each step of the loop is heard", _heard(), ["boss_burst", "exit_open", "boss_dash"])
	_run_boss(boss, 7.5)
	_check("so is the loop starting over", [_heard().has("boss_rewind"), Sound.music], [true, &"boss"])
	_run_boss(boss, 4.0)
	boss._exit.take_damage(LETHAL)
	_check("breaking the loop changes the music", [_heard().has("loop_broken"), Sound.music], [true, &"boss_broken"])
	_run_boss(boss, 8.5)
	_check("until it starts looping again", Sound.music, &"boss")
	boss._break_loop()
	boss.take_damage(LETHAL)
	_check("winning is heard", [_heard().has("boss_down"), _heard().has("lose"), Sound.music], [true, false, &""])
	main.stage.state = main.stage.State.GOAL
	await get_tree().process_frame
	_check("the stage music comes back if the run carries on", Sound.music, &"stage")

	# The Worst Case's music follows how much damage it blocks.
	await _fresh_run()
	SceneManager.stage_index = 1
	main.stage.begin(1)
	main.stage._send_boss()
	var worst_case: Node2D = enemies.get_children().back()
	worst_case.set_physics_process(false)
	_check("the Worst Case has its own music", Sound.music, &"worst_case")
	for i in 13:
		_spawn(Vector2(400, i * 40)).speed = 0.0
	for crowd in ["a crowd", "no crowd"]:
		if crowd == "no crowd":
			for enemy in enemies.get_children():
				if enemy != worst_case:
					enemy.free()
		await get_tree().create_timer(1.3).timeout
		_check("its music follows " + crowd, main.get_node("GameSounds")._boss_level, worst_case.blocked())
	_check("which blocks nothing", worst_case.blocked(), 0.0)
	SceneManager.stage_index = 0

	# Enemies that do something special.
	await _fresh_run()
	_silent_sounds()
	_spawn(Vector2(200, 0))
	var bubble := _add_enemy_scene("res://Scenes/bubble.tscn", player.global_position + Vector2(300, 0))
	bubble._swap_forward()
	_check("Bubble's swap is heard", _heard(), ["swap"])
	_silent_sounds()
	bubble._swap_forward()
	_check("but not when it stays put", _heard(), [])
	var searcher := _add_enemy_scene("res://Scenes/binary_searcher.tscn", player.global_position + Vector2(400, 0))
	await _physics(75)
	_check("Binary Searcher warns before it jumps", _heard(), ["jump_mark"])
	await _physics(30)
	_check("and is heard landing", [_heard().has("jump"), is_instance_valid(searcher)], [true, true])

func _test_linear_sounds() -> void:
	await _start_stage(2)
	var puzzle: Node2D = main.get_node("Puzzle")
	_silent_sounds()
	puzzle._open(player.global_position + Vector2(300, 0))
	_check("the puzzle opening", _heard(), ["puzzle_open"])
	for pad in [1, 3]:
		puzzle.press(pad)
	_check("each arrow has its own sound", _heard(), ["puzzle_open", "puzzle_a", "puzzle_b"])
	for pad in [1, 1]:
		puzzle.press(pad)
	_silent_sounds()
	puzzle.press(3)
	_check("the last step leads into solving it", _heard(), ["puzzle_b", "puzzle_solve"])

	var scalar := _add_enemy_scene("res://Scenes/scalar.tscn", player.global_position + Vector2(300, 0))
	_silent_sounds()
	scalar._scale_others()
	_check("a Scalar with nothing to double is quiet", _heard(), [])
	_spawn(Vector2(350, 0))
	scalar._scale_others()
	_check("doubling is heard", _heard(), ["double_up"])
	_silent_sounds()
	_add_enemy_scene("res://Scenes/eigenvector.tscn", player.global_position + Vector2(500, 0))
	await _physics(2)
	_check("so is an Eigenvector taking aim", _heard(), ["charge"])

	main.stage._send_boss()
	var boss: Node2D = enemies.get_children().back()
	boss.global_position = player.global_position + Vector2(400, 0)
	_check("the Singular Matrix has its own music", Sound.music, &"singular")
	_silent_sounds()
	boss._squash_in = boss.WARN_SECONDS + 0.02
	await _physics(4)
	_check("it warns once before it squashes", _heard(), ["squash_warn"])
	boss._squash_in = 0.01
	await _physics(2)
	_check("and then squashes", _heard().has("squash"), true)
	boss.set_physics_process(false)
	for across in [0.0, PI / 2.0]:
		boss.second = boss.first + across
		_silent_sounds()
		var shot := weapon.spawn_shot(boss.global_position, Vector2.RIGHT, 1)
		main.get_node("GameSounds")._on_shot_hit(boss, shot)
		shot.free()
		_check("shots at determinant %d" % boss.determinant(), _heard(), ["hit" if across > 0.0 else "blocked"])
	main.get_node("GameSounds")._boss_level = 0.9
	await get_tree().create_timer(0.6).timeout
	_check("its music follows the determinant", main.get_node("GameSounds")._boss_level, 1.0)
	SceneManager.stage_index = 0

func _test_calculus_sounds() -> void:
	await _fresh_run()
	var game_sounds: Node = main.get_node("GameSounds")
	_silent_sounds()
	for i in 5:
		Sound.play(&"grow")
		await get_tree().create_timer(0.06).timeout
	_check("a crowd that keeps growing isn't a constant noise", Sound.count_playing(&"grow"), 1)

	# Each term caught in a row is a higher note.
	_silent_sounds()
	game_sounds._on_enemy_acted("terms")
	for i in 3:
		game_sounds._on_enemy_acted("catch")
		await get_tree().create_timer(0.06).timeout
	var pitches := Sound._playing().filter(func(voice: AudioStreamPlayer) -> bool: return voice.get_meta("sound") == &"term_catch") \
		.map(func(voice: AudioStreamPlayer) -> float: return snappedf(voice.pitch_scale, 0.01))
	_check("catches in a row climb the scale", pitches, [1.0, 1.19, 1.33])
	_silent_sounds()
	game_sounds._on_enemy_acted("terms")
	game_sounds._on_enemy_acted("catch")
	_check("and start again with the next terms", Sound._playing().map(func(voice: AudioStreamPlayer) -> float: return voice.pitch_scale), [1.0, 1.0])

	game_sounds._boss_level = 1.0
	game_sounds._on_enemy_acted("converge")
	await get_tree().create_timer(0.7).timeout
	_check("the music comes to rest when it converges", [game_sounds._boss_level, _heard().has("converge")], [0.0, true])

	# Only a boss's shots sound like a burst.
	for from_boss in [true, false]:
		_silent_sounds()
		var shot: Node2D = load("res://Scripts/enemy_shot.gd").new()
		shot.from_boss = from_boss
		projectiles.add_child(shot)
		_check("a burst is heard for a shot from %s" % ("a boss" if from_boss else "an enemy"), _heard().has("boss_burst"), from_boss)
		shot.free()

func _test_editor_sounds() -> void:
	await _fresh_run()
	BlockCatalog.apply_grant(&"train")
	_silent_sounds()
	editor.open()
	_check("opening the editor", _heard(), ["editor_open"])
	_check("the music is muffled in menus", await _music_muffled(), true)
	_silent_sounds()
	var train := _place(&"train", Vector2(400, 400))
	_check("placing a block", _heard(), ["block_place"])
	_silent_sounds()
	editor.graph.connection_request.emit(&"hat", 0, train, 0)
	_check("one thread can't split", _heard(), ["wire_refused"])
	_silent_sounds()
	editor.graph.connection_request.emit(&"shoot", 0, train, 0)
	_check("wiring blocks together", _heard(), ["wire_on"])
	editor.graph.disconnection_request.emit(&"shoot", 0, train, 0)
	_check("unwiring them", _heard(), ["wire_on", "wire_off"])
	_silent_sounds()
	editor._delete_node(editor.graph.get_node(NodePath(train)))
	_check("removing a block", _heard(), ["block_remove"])
	_silent_sounds()
	editor._on_apply()
	_check("applying", _heard(), ["editor_apply"])
	_check("the music is clear again", await _music_muffled(), false)

func _music_muffled() -> bool:
	for i in 2:
		await get_tree().process_frame
	return AudioServer.is_bus_effect_enabled(AudioServer.get_bus_index(&"Music"), 0)

func _missing_sound_files() -> Array:
	var files := Sound.EFFECTS.keys()
	for track in Sound.MUSIC:
		for layer in Sound.MUSIC[track]:
			files.append(layer[0])
	return files.filter(func(file: String) -> bool: return Sound._load_file(file) == null)

func _actions_without_sound() -> Array:
	var game_sounds: Script = load("res://Scripts/game_sounds.gd")
	var elsewhere := [&"background_bot", &"breakpoint", &"try_catch"]
	return BlockCatalog._specs.keys().filter(func(type: StringName) -> bool:
		return BlockCatalog.is_action(type) and not elsewhere.has(type) and not Sound.EFFECTS.has(game_sounds.ACTIONS.get(type, &"")))

# Stop everything, and use seconds of silence for each sound so the tests can see what plays.
func _silent_sounds() -> void:
	var seconds := PackedByteArray()
	seconds.resize(20000)
	for sound in Sound.EFFECTS:
		var silence := AudioStreamWAV.new()
		silence.data = seconds
		silence.mix_rate = 5000
		Sound._streams[sound] = silence
	for voice in Sound._voices:
		voice.stop()
	Sound._last_start.clear()

# Everything playing, oldest first.
func _heard() -> Array:
	var names := Sound._last_start.keys().filter(func(sound: StringName) -> bool: return Sound.count_playing(sound) > 0)
	return names.map(func(sound: StringName) -> String: return String(sound))

func _open_stages() -> void:
	SceneManager.go_to_menu()
	for i in 3:
		await get_tree().process_frame
	get_tree().current_scene.play_button.pressed.emit()
	for i in 3:
		await get_tree().process_frame

# Beat stage 1 and carry on: everything the run has earned must come along.
func _test_continuing() -> void:
	await _fresh_run()
	BlockCatalog.apply_grant(&"train")
	BlockCatalog.apply_grant(&"weights")
	player.current_health = 40
	main.run_time = 700.0
	var spawner := main.get_node("Spawner")
	spawner.stage_time = 700.0
	main.stage._send_boss()
	var boss: Node2D = enemies.get_children().back()
	boss._break_loop()
	weapon.op_breakpoint()
	player.current_xp = player.xp_needed - 1  # the kill also earns a level
	boss.take_damage(LETHAL)
	await get_tree().create_timer(1.8).timeout
	_check("winning offers to continue", _end_text().contains("Continue to Algorithms"), true)
	_end_button("Continue to Algorithms").pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	_check("continuing starts the next stage from the beginning", [main.stage.data["title"], main.stage.state, spawner.stage_time < 1.0, main.stage.goal_value()],
		["Algorithms", main.stage.State.GOAL, true, 0.0])
	_check("continuing keeps the run", [BlockCatalog.get_owned(&"train"), BlockCatalog.bonus(&"weights"), player.current_level, main.run_time >= 700.0], [1, 0.2, 3, true])
	_check("continuing heals and clears the field", [player.current_health, projectiles.get_child_count(), main.hud.boss_bar.visible], [player.max_health, 0, false])
	var picks := 0
	while level_up.visible and picks < 5:
		level_up._on_choice_pressed(&"weights")
		picks += 1
	_check("both levels earned from the boss still get their cards", picks, 2)
	_check("the game goes on", [get_tree().paused, main.end_screen.visible], [false, false])
	player.level_up()
	_check("later level-ups work too", level_up.visible, true)
	level_up._on_choice_pressed(&"weights")

	player.take_damage(LETHAL)
	await get_tree().create_timer(1.3).timeout
	_check("dying later names the stage it happened in", _end_text().contains("Stage: Algorithms") and not _end_text().contains("Stage complete!"), true)
	SceneManager.stage_index = 0

func _test_algorithm_enemies() -> void:
	await _fresh_run()
	player.global_position = Vector2.ZERO
	var bubble := _add_enemy_scene("res://Scenes/bubble.tscn", Vector2(300, 0))
	var ahead := _add_enemy_scene("res://Scenes/enemy.tscn", Vector2(200, 0))
	var boss := _add_enemy_scene("res://Scenes/enemy.tscn", Vector2(150, 0))
	boss.is_boss = true
	bubble._swap_forward()
	_check("Bubble swaps with the enemy ahead, but never a boss", [bubble.position, ahead.position, boss.position], [Vector2(200, 0), Vector2(300, 0), Vector2(150, 0)])
	bubble._swap_forward()
	_check("Bubble stays put at the front", bubble.position, Vector2(200, 0))

	_clear_enemies()
	var searcher := _add_enemy_scene("res://Scenes/binary_searcher.tscn", Vector2(400, 0))
	searcher.speed = 0.0
	var distances: Array = []
	for i in 4:
		searcher._jump_in = 0.4
		await _physics(2)
		_check("Binary Searcher shows where it will land (%d)" % i, searcher._landing != null, i < 3)
		searcher._jump_in = 0.0
		await _physics(2)
		distances.append(roundi(searcher.position.length()))
	_check("Binary Searcher halves the distance until it's close", distances, [200, 100, 50, 50])

func _test_worst_case() -> void:
	await _fresh_run()
	player.global_position = Vector2.ZERO
	SceneManager.stage_index = 1
	main.stage.begin(1)
	main.get_node("Spawner").set_process(false)
	main.stage._send_boss()
	var boss: Node2D = enemies.get_children().back()
	boss.set_physics_process(false)
	var full: int = boss.current_health
	boss.take_damage(100)
	_check("Worst Case: a small input blocks nothing", full - boss.current_health, 100)
	for i in 40:
		_spawn(Vector2(400, 0))
	boss.take_damage(100)
	_check("Worst Case: a big input blocks 80%", full - boss.current_health, 120)
	_check("Worst Case: says what n is", boss.status_text().contains("n = 40") and boss.status_text().contains("80%"), true)
	boss._add_input()
	_check("Worst Case: adds to its input", boss.input_size(), 47)
	boss._burst()
	_check("Worst Case: shots are capped", get_tree().get_nodes_in_group("enemy_shots").size(), 18)
	player.max_health = 9999
	player.current_health = 9999
	boss.set_physics_process(true)
	await _physics(5)
	boss.take_damage(LETHAL * 10)
	_check("Worst Case: beating it clears the stage", main.stage.state, main.stage.State.CLEARED)
	await get_tree().create_timer(1.8).timeout
	_check("beating stage 2 offers stage 3", _end_text().contains("Continue to Linear Algebra"), true)
	SceneManager.stage_index = 0

func _start_stage(index: int) -> void:
	await _fresh_run()
	player.global_position = Vector2.ZERO
	SceneManager.stage_index = index
	main.stage.begin(index)
	main.get_node("Spawner").set_process(false)

# Run onto a pad and off again.
func _use_pad(puzzle: Node2D, pad: int) -> void:
	player.global_position = puzzle.global_position + puzzle.PADS[pad]["at"]
	await _physics(3)
	player.global_position = puzzle.global_position + Vector2(0, 200)
	await _physics(3)

func _test_vector_puzzle() -> void:
	await _start_stage(2)
	var puzzle: Node2D = main.get_node("Puzzle")
	var spawner := main.get_node("Spawner")
	var heard: Array = []
	puzzle.acted.connect(func(what: String) -> void: heard.append(what))
	await _physics(3)
	_check("the puzzle waits for its time", [puzzle.is_open, puzzle.visible, main.stage.goal_text()], [false, false, "Puzzle 1 of 3 opens in 00:15"])
	spawner.stage_time = puzzle.rounds[0]["from"]
	await _physics(3)
	_check("the first round opens near the player", [puzzle.is_open, roundi(puzzle.global_position.length())], [true, 420])
	_check("the goal says what to do", main.stage.goal_text(), "Puzzle 1 of 3: reach the target")
	_check("a banner explains it", main.hud.banner.get_node("Title").text, "Reach the target")

	# Every round has to be solvable, with every step on the grid.
	for pad in [1, 1, 1]:
		await _use_pad(puzzle, pad)
	_check("standing on a pad once adds one step", puzzle.counts, [3, 0])
	await _use_pad(puzzle, 0)
	_check("the minus pad takes a step back", puzzle.tip(), Vector2i(2, 0))
	for pad in [1, 1, 1]:
		await _use_pad(puzzle, pad)
	_check("steps can't leave the grid", puzzle.tip(), Vector2i(4, 0))
	await _use_pad(puzzle, 0)
	await _use_pad(puzzle, 3)
	var near := _add_enemy_scene("res://Scenes/enemy.tscn", puzzle.PADS[3]["at"] + puzzle.global_position + Vector2(90, 0))
	near.speed = 0.0
	var before := near.global_position
	await _use_pad(puzzle, 3)
	_check("reaching the target solves the round", [puzzle.solved, puzzle.is_open, main.stage.goal_value()], [1, false, 1.0])
	await _physics(20)
	_check("solving pushes enemies away", near.global_position.distance_to(before) > 60.0, true)
	near.free()

	player.global_position = Vector2.ZERO
	spawner.stage_time = puzzle.rounds[1]["from"]
	await _physics(3)
	for pad in [1, 1, 3]:
		await _use_pad(puzzle, pad)
	_check("the slanted round is solved by 2a + 1b", puzzle.solved, 2)

	player.global_position = Vector2.ZERO
	spawner.stage_time = puzzle.rounds[2]["from"]
	await _physics(3)
	for pad in [1, 0]:
		await _use_pad(puzzle, pad)
	_check("no new arrow at first", puzzle.new_arrow_at, null)
	await _use_pad(puzzle, 3)
	_check("after three tries a new b appears", [puzzle.new_arrow_at != null, main.stage.goal_text()], [true, "Puzzle 3 of 3: fetch the new b"])
	_check("away from the pads", puzzle.PADS.all(func(pad: Dictionary) -> bool:
		return puzzle.new_arrow_at.distance_to(puzzle.global_position + pad["at"]) > 100.0), true)
	player.global_position = puzzle.new_arrow_at
	await _physics(3)
	_check("fetching it swaps b and starts the sum again", [puzzle.arrows, puzzle.counts, puzzle.new_arrow_at], [[Vector2i(1, 1), Vector2i(-1, 1)], [0, 0], null])
	for pad in [1, 3, 3]:
		await _use_pad(puzzle, pad)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("each thing that happens in the puzzle is announced", ["open", "refuse", "solve", "new_arrow", "pick_up"].map(heard.count), [3, 1, 3, 1, 1])
	_check("and each step says which arrow it was", heard.count("step_a") + heard.count("step_b"), 18)
	_check("solving all three brings the boss", [puzzle.solved, main.stage.state], [3, main.stage.State.WARNING])

	# Rounds marked as impossible really are, and the others aren't.
	for i in main.stage.data["puzzle"].size():
		var row: Dictionary = main.stage.data["puzzle"][i]
		var det: int = row["a"].x * row["b"].y - row["a"].y * row["b"].x
		_check("round %d: a and b are on one line only if b gets swapped" % (i + 1), det == 0, row.has("swap"))

	await _start_stage(0)
	await _physics(3)
	_check("other stages have no puzzle", [puzzle_is_idle(), main.stage.goal_text().contains("Infinite Loop")], [true, true])
	SceneManager.stage_index = 0

func puzzle_is_idle() -> bool:
	return not main.get_node("Puzzle").is_open and not main.get_node("Puzzle").visible

func _test_linear_enemies() -> void:
	await _fresh_run()
	player.global_position = Vector2.ZERO
	var scalar := _add_enemy_scene("res://Scenes/scalar.tscn", Vector2(300, 0))
	var close := _add_enemy_scene("res://Scenes/enemy.tscn", Vector2(300, 100))
	var far := _add_enemy_scene("res://Scenes/enemy.tscn", Vector2(300, 400))
	var boss := _add_enemy_scene("res://Scenes/enemy.tscn", Vector2(300, -100))
	boss.is_boss = true
	var full: int = close.current_health
	var doubled: Array = []
	scalar.acted.connect(func(what: String) -> void: doubled.append(what))
	scalar._scale_others()
	scalar._scale_others()
	_check("Scalar is only announced when it doubles something", doubled, ["double"])
	_check("Scalar doubles enemies near it once, but not bosses", [close, far, boss].map(func(e: Node2D) -> int: return e.current_health), [full * 2, full, full])

	_clear_enemies()
	var arrow := _add_enemy_scene("res://Scenes/eigenvector.tscn", Vector2(400, 0))
	await _physics(5)
	player.global_position = Vector2(0, 300)
	var slow: float = arrow.velocity.length()
	await _physics(40)
	_check("Eigenvector keeps its direction", absf(arrow.position.y) < 1.0 and arrow.position.x < 400.0, true)
	_check("Eigenvector gets faster", arrow.velocity.length() > slow * 1.2, true)
	arrow.push_by(Vector2(0, 100))
	_check("Eigenvector can't be pushed off its line", arrow._push, Vector2.ZERO)
	arrow.global_position = Vector2(-500, 300)
	await _physics(2)
	_check("Eigenvector aims again when brought back", arrow.heading.distance_to(Vector2.RIGHT) < 0.01, true)

	_clear_enemies()
	player.global_position = Vector2.ZERO
	_add_enemy_scene("res://Scenes/rotation_matrix.tscn", Vector2(500, 0))
	await _physics(100)
	var square: Object = enemies.get_child(0).square
	_check("Rotation Matrix is four enemies", enemies.get_child_count(), 4)
	_check("they form a square", enemies.get_children().all(func(e: Node2D) -> bool: return e.global_position.distance_to(e.corner_position()) < 30.0), true)
	_check("which comes closer", square.center.x < 480.0, true)
	enemies.get_child(0).free()
	var angle: float = square.angle
	await _physics(5)
	_check("the rest keep turning without the first", square.angle > angle, true)
	enemies.get_child(0).global_position = Vector2(-700, 0)
	await _physics(3)
	_check("brought back together", enemies.get_children().all(func(e: Node2D) -> bool: return e.global_position.x < -500.0), true)

func _test_singular_matrix() -> void:
	await _start_stage(2)
	main.stage._send_boss()
	var boss: Node2D = enemies.get_children().back()
	boss.global_position = Vector2(300, 0)
	player.max_health = 9999
	player.current_health = 9999
	await _physics(2)
	var full: int = boss.current_health
	boss.second = boss.first
	boss.take_damage(100)
	_check("Singular Matrix: nothing gets through when its arrows line up", full - boss.current_health, 0)
	boss.second = boss.first + PI
	boss.take_damage(100)
	_check("Singular Matrix: opposite arrows are on one line too", full - boss.current_health, 0)
	boss.second = boss.first + PI / 2.0
	boss.take_damage(100)
	_check("Singular Matrix: a right angle lets everything through", full - boss.current_health, 100)
	boss.second = boss.first + PI / 6.0
	boss.take_damage(100)
	_check("Singular Matrix: in between, the determinant decides", full - boss.current_health, 150)

	var acts: Array = []
	boss.acted.connect(func(what: String) -> void: acts.append(what))
	boss._squash_in = boss.WARN_SECONDS + 0.05
	await _physics(100)
	_check("Singular Matrix: warns once, then squashes", acts, ["warn", "squash"])

	boss.second = boss.first + 0.5
	boss._squash_in = 9.0
	await _physics(80)
	_check("Singular Matrix: the arrows line up again if you stand still", boss.determinant() < 0.05, true)

	boss.set_physics_process(false)
	boss.global_position = Vector2(300, 0)
	boss.second = PI / 2.0
	var beside := _spawn(Vector2(450, 100))
	var health: int = player.current_health
	boss._squash()
	_check("Singular Matrix: squashes enemies onto its line", beside.global_position.distance_to(Vector2(300, 100)) < 1.0, true)
	_check("Singular Matrix: off the line is safe", player.current_health, health)
	var flash: Node2D = projectiles.get_children().back()
	_check("Singular Matrix: the flash is exactly where it hits", [flash.strip, flash.width, flash.points[0].distance_to(flash.points[1])],
		[true, boss.LINE_HALF_WIDTH * 2.0, boss.LINE_LENGTH * 2.0])
	boss.second = PI
	boss._squash()
	_check("Singular Matrix: on the line hurts", player.current_health < health, true)
	boss.second = PI / 2.0
	boss.take_damage(LETHAL * 10)
	_check("Singular Matrix: beating it clears the stage", main.stage.state, main.stage.State.CLEARED)
	await get_tree().create_timer(1.8).timeout
	_check("and offers the next one", _end_text().contains("Continue to Calculus"), true)
	SceneManager.stage_index = 0

func _calculus_run() -> void:
	SceneManager.stage_index = 3
	await _fresh_run()
	level_up.hide()
	get_tree().paused = false

func _test_curve() -> void:
	await _calculus_run()
	var spawner := main.get_node("Spawner")
	var seconds: float = spawner.pacing["curve"]["seconds"]
	_check("a wave starts low, peaks halfway and comes back down",
		[spawner.rate_at(seconds / 2.0) > spawner.rate_at(0.0) * 3.0, spawner.rate_at(seconds) < spawner.rate_at(seconds / 2.0)], [true, true])
	var with_waves := 0.0
	var without := 0.0
	for i in 300:
		with_waves += spawner.rate_at(i)
		without += lerpf(spawner.pacing["spawns"][0], spawner.pacing["spawns"][1], i / 600.0)
	_check("waves don't change how many come in all", absf(with_waves / without - 1.0) < 0.05, true)
	spawner.stage_time = 4.0
	for i in 3:
		await get_tree().process_frame
	_check("the first wave is announced", main.hud.banner.get_node("Title").text, "Enemies follow the curve")

	var curve: Control = main.hud.curve
	_check("the curve is on screen", [curve.visible, _on_screen(curve)], [true, true])
	for moment in [[0.25, "more coming"], [0.5, "steady"], [0.75, "calming down"]]:
		spawner.stage_time = seconds * (2.0 + moment[0])
		await get_tree().process_frame
		_check("the slope says what's next: " + moment[1], main.hud.goal.text.ends_with(", " + moment[1]), true)
	_check("it's clear of the goal and the messages", [curve.get_global_rect().intersects(main.hud.goal.get_global_rect()),
		curve.get_global_rect().intersects(main.hud.banner.get_global_rect())], [false, false])

	spawner.stage_time = 60.0  # past the second message
	for i in 2:
		await get_tree().process_frame
	spawner.sent = 0
	for i in 7:
		spawner.add_enemy(ENEMY, Vector2(400, i * 50))
	spawner.stage_time = 150.0
	for i in 3:
		await get_tree().process_frame
	_check("the area is the number that came", main.hud.banner.get_node("Title").text, "7 enemies so far")
	spawner.stage_time = 300.0
	for i in 2:
		await get_tree().process_frame
	_check("the boss comes after five minutes", main.stage.state, main.stage.State.WARNING)
	await get_tree().process_frame
	_check("the curve makes room for it", curve.visible, false)
	SceneManager.stage_index = 0
	await _fresh_run()
	_check("other stages have no curve", main.hud.curve.visible, false)

func _test_calculus_enemies() -> void:
	await _fresh_run()
	var hunter := _add_enemy_scene("res://Scenes/derivative.tscn", Vector2(400, 0))
	hunter.set_physics_process(false)
	hunter._aim()
	_check("Derivative goes straight for a player who stands still", hunter.spot, player.global_position)
	player.velocity = Vector2(0, 300)
	hunter._aim()
	_check("and ahead of one who's moving", hunter.spot.y > player.global_position.y + 200.0, true)
	player.velocity = Vector2.ZERO
	hunter.free()

	var sum := _add_enemy_scene("res://Scenes/riemann_sum.tscn", Vector2(500, 0))
	sum.speed = 0.0
	var first: Array = [sum.max_health, sum.scale.x, sum.xp_value]
	await _physics(int(sum.GROW_SECONDS * 60) * 2 + 10)
	_check("Riemann Sum adds a bar at a time", sum.bars, 3)
	_check("and gets tougher, bigger and worth more", [sum.max_health > first[0], sum.current_health, sum.scale.x > first[1], sum.xp_value > first[2]],
		[true, sum.max_health, true, true])
	for i in 20:
		if sum.bars < sum.MAX_BARS:
			sum._grow()
	sum._grow_in = 0.01
	await _physics(3)
	_check("up to a point", sum.bars, sum.MAX_BARS)
	sum.free()

	var ring := _add_enemy_scene("res://Scenes/asymptote.tscn", Vector2(420, 0))
	ring._shoot_in = 100.0
	var gaps: Array = []
	for i in 3:
		await _physics(60)
		gaps.append(ring.global_position.distance_to(player.global_position) - ring.RING)
	_check("Asymptote gets closer, by less each time", [gaps[0] > gaps[1], gaps[1] > gaps[2], gaps[0] - gaps[1] > gaps[1] - gaps[2]], [true, true, true])
	_check("and never crosses its ring", gaps[2] > 0.0, true)
	ring._shoot_in = 0.01
	await _physics(3)
	_check("it shoots instead", get_tree().get_nodes_in_group("enemy_shots").size(), 1)

func _test_divergence() -> void:
	await _calculus_run()
	main.stage._send_boss()
	var boss: Node2D = enemies.get_children().back()
	boss.global_position = player.global_position + Vector2(400, 0)
	boss.speed = 0.0
	var acts: Array = []
	boss.acted.connect(func(what: String) -> void: acts.append(what))
	var terms := func() -> Array: return get_tree().get_nodes_in_group("series_terms").filter(func(t: Node) -> bool: return not t.is_queued_for_deletion())
	await _physics(int(boss.PAUSE_SECONDS * 60) + 5)
	_check("Divergence sends out its first terms", [terms.call().size(), boss.left], [boss.FIRST_TERMS, boss.FIRST_TERMS])
	var full: int = boss.current_health
	boss.take_damage(1000)
	_check("Divergence blocks part of the damage", full - boss.current_health, roundi(1000 * (1.0 - boss.blocked())))

	# Miss just one: it comes back as two.
	for term in terms.call().slice(1):
		term.set_physics_process(false)
		term.caught.emit()
		term.queue_free()
	boss._time = 0.01
	await _physics(3)
	_check("a missed term comes back as two", boss.sent, 2)
	_check("and fires at the player", get_tree().get_nodes_in_group("enemy_shots").size(), 1)
	# Miss them all, over and over.
	for i in 5:
		boss._send_terms()
		boss._add_up()
		await get_tree().physics_frame
	_check("missing them all makes it grow, up to a point", [boss.sent, boss.divergence()], [boss.MAX_TERMS, 1.0])

	# Really run over them.
	for shot in get_tree().get_nodes_in_group("enemy_shots"):
		shot.free()
	boss.sent = 2
	boss._time = 0.01
	await _physics(3)
	acts.clear()
	await _physics(60)  # until they're clear of the boss, which would push the player away
	for term in terms.call():
		player.global_position = term.global_position
		await _physics(2)
	_check("running over every term makes it converge", [acts, boss.converged_left > 0.0], [["catch", "catch", "converge"], true])
	full = boss.current_health
	boss.take_damage(1000)
	_check("then everything gets through", [full - boss.current_health, boss.divergence()], [1000, 0.0])
	boss.converged_left = 0.01
	await _physics(3)
	_check("until it diverges again", [boss.converged_left <= 0.0, boss.sent, acts.back()], [true, boss.FIRST_TERMS, "diverge"])

	boss._send_terms()
	boss.take_damage(LETHAL * 10)
	await get_tree().process_frame
	_check("beating it clears the stage and its terms", [main.stage.state, terms.call().size()], [main.stage.State.CLEARED, 0])
	await get_tree().create_timer(1.8).timeout
	_check("the last built stage doesn't offer to continue", _end_text().contains("Continue"), false)
	SceneManager.stage_index = 0

func _test_calculus_blocks() -> void:
	await _action_scene(&"integral", [Vector2(100, 0), Vector2(500, 0)], [1000, 1000])
	_check("Integral has nothing to add up at first", _count_hurt(), 0)
	enemies.get_child(1).take_damage(200)
	weapon.op_integral()
	_check("then releases a tenth of the damage done, nearby", enemies.get_children().map(func(e: Node) -> int: return e.current_health), [980, 800])
	weapon.op_integral()
	_check("and starts over, without counting itself", enemies.get_child(0).current_health, 980)
	enemies.get_child(1).current_health = 100000
	enemies.get_child(1).take_damage(50000)
	weapon.op_integral()
	_check("it has a limit", 980 - enemies.get_child(0).current_health, int(weapon.projectile_damage * weapon.INTEGRAL_MOST))

	await _action_scene(&"taylor_series", [Vector2(300, 0)])
	var shots := projectiles.get_children().filter(func(c: Node) -> bool: return c is Area2D)
	var errors := shots.map(func(shot: Node) -> float: return absf(shot.direction.angle()))
	var damages := shots.map(func(shot: Node) -> int: return shot.damage)
	var sorted_errors := errors.duplicate()
	sorted_errors.sort()
	sorted_errors.reverse()
	_check("Taylor Series aims better with every shot", [errors.size(), errors == sorted_errors, errors.back() < 0.001], [5, true, true])
	_check("and hits harder", damages.back() > damages.front(), true)

	await _fresh_run()
	var near := _spawn(Vector2(120, 0))
	var far := _spawn(Vector2(500, 0))
	player.approach_limit(2.0)
	_check("Limit slows down enemies that are close, the closer the more", [player.slowdown(0.0) < player.slowdown(100.0), player.slowdown(100.0) < 1.0, player.slowdown(500.0)], [true, true, 1.0])
	await _physics(3)
	_check("and they really are slower", near.velocity.length() < far.velocity.length() * 0.8, true)
	near.is_boss = true
	_check("but not a boss", near._slowdown(), 1.0)
	player._limit_left = 0.0
	_check("it wears off", player.slowdown(0.0), 1.0)

	await _fresh_run()
	weapon._crowd_log.clear()
	_check("Rate of Change is 0 with nothing going on", weapon.op_rate_of_change(), 0)
	for i in 8:
		weapon._log_crowd(weapon.CROWD_LOG_SECONDS)
	for i in 4:
		_spawn(Vector2(300, i * 60))
	_check("it's above 0 as a crowd grows", weapon.op_rate_of_change(), 4)
	for i in 8:
		weapon._log_crowd(weapon.CROWD_LOG_SECONDS)
	_check("and 0 again once it stops", weapon.op_rate_of_change(), 0)
	for enemy in enemies.get_children():
		enemy.free()
	_check("and below 0 as it shrinks", weapon.op_rate_of_change(), -4)

func _test_algorithm_blocks() -> void:
	# The strongest is hit hardest, so check the order through the damage.
	await _action_scene(&"sort", [Vector2(100, 0), Vector2(200, 0), Vector2(300, 0)], [300, 100, 200])
	_check("Sort hits harder up the order", enemies.get_children().map(func(e: Node) -> int: return e.current_health), [300 - 15, 100 - 7, 200 - 11])

	await _action_scene(&"binary_search", [Vector2(100, 0), Vector2(200, 0)], [100, 201])
	_check("Binary Search halves the healthiest", enemies.get_children().map(func(e: Node) -> int: return e.current_health), [100, 100])
	enemies.get_child(1).is_boss = true
	enemies.get_child(1).current_health = 1000
	weapon.op_binary_search()
	_check("Binary Search doesn't halve a boss", enemies.get_child(1).current_health, 1000 - 19)

	await _action_scene(&"hash_table", [Vector2(400, 0)])
	_check("Hash Table hits at once", _count_hurt(), 1)

	# Three in a row lead to the far one; the fourth is off to the side.
	await _action_scene(&"shortest_path", [Vector2(150, 20), Vector2(300, -20), Vector2(0, 280), Vector2(450, 0)])
	_check("Shortest Path goes through the crowd, not across it", _hurt_flags(), [true, true, false, true])

func _test_linear_blocks() -> void:
	await _action_scene(&"projection", [Vector2(80, 0), Vector2(150, 90), Vector2(-100, -80), Vector2(500, 90)])
	_check("Projection draws a straight line", projectiles.get_children().back().traced, false)
	_check("Projection hurts nearby enemies", _hurt_flags(), [true, true, true, false])
	await _physics(60)
	_check("Projection slides them onto the line", enemies.get_children().map(func(e: Node2D) -> bool: return absf(e.position.y) < 15.0), [true, true, true, false])

	await _action_scene(&"transform", [Vector2(0, 300)])
	var shot := weapon.spawn_shot(Vector2(0, 100), Vector2.RIGHT, 10)
	weapon.op_transform()
	_check("Transform turns shots towards the nearest enemy", shot.direction.distance_to(Vector2.DOWN) < 0.01, true)
	shot._hit[enemies.get_child(0)] = true
	shot.direction = Vector2.RIGHT
	weapon.op_transform()
	_check("but not back to one it already hit", shot.direction, Vector2.RIGHT)

	# Only the shots after it, on the same thread, and only for this event.
	await _fresh_run()
	_spawn(Vector2(300, 0))
	_use_program({&"hat": &"on_fire_tick", &"near": &"find_nearest_enemy", &"one": &"shoot_toward", &"scale": &"scale", &"two": &"shoot_toward", &"other": &"shoot_toward"}, [
		[&"hat", &"next", &"one", &"exec"], [&"one", &"next", &"scale", &"exec"], [&"scale", &"next", &"two", &"exec"], [&"hat", &"next", &"other", &"exec"],
		[&"near", &"enemy", &"one", &"target"], [&"near", &"enemy", &"two", &"target"], [&"near", &"enemy", &"other", &"target"],
	])
	weapon.execute()
	var usual: float = weapon.projectile_speed
	_check("Scale doubles the speed of the shots after it", projectiles.get_children().map(func(p: Node) -> float: return p.speed), [usual, usual * 2.0, usual])
	_check("and their size", is_equal_approx(projectiles.get_child(1).scale.x, projectiles.get_child(0).scale.x * 2.0), true)

	player.facing = Vector2.UP
	var ahead := _spawn(Vector2(0, -200))
	var beside := _spawn(Vector2(200, 0))
	var behind := _spawn(Vector2(0, 200))
	_check("Dot Product: ahead, beside, behind", [ahead, beside, behind].map(func(e: Node2D) -> int: return roundi(weapon.op_dot_product(e))), [1, 0, -1])
	_check("Dot Product: no enemy", weapon.op_dot_product(null), 0.0)

func _test_pretrained_models() -> void:
	var models: Dictionary = main.Pretrained.MODELS
	for start in [[1, 30], [2, 46]]:
		var stage: int = start[0]
		var level: int = start[1]
		SceneManager.stage_index = stage
		for id in models:
			await _fresh_run()
			var title: String = models[id]["title"]
			_check("stage %d, %s: offered before a fresh start" % [stage + 1, title], [level_up.visible, level_up.choices_container.get_child_count()], [true, 3])
			for btn in level_up.choices_container.get_children():
				_check("stage %d, %s: the card's text fits (%s)" % [stage + 1, title, btn.get_child(0).get_child(0).get_child(2).text],
					btn.get_child(0).get_combined_minimum_size().y <= btn.custom_minimum_size.y, true)
			level_up._on_choice_pressed(id)
			_check("stage %d, %s: opens in the editor with no problems" % [stage + 1, title], [editor.visible, editor._validate()], [true, []])
			var placed := {}
			for node in weapon.get_program().nodes:
				placed[node.type] = placed.get(node.type, 0) + 1
			var spare := BlockCatalog.get_owned_types().filter(func(t: StringName) -> bool: return placed.get(t, 0) != BlockCatalog.get_owned(t))
			_check("stage %d, %s: every block is owned and used" % [stage + 1, title], spare, [])
			_check("stage %d, %s: starts at the right level" % [stage + 1, title], [player.current_level, player.xp_needed, main.stage.goal_value()], [level, level * 10, 0.0])
			editor._on_apply()
			for i in 3:
				_spawn(Vector2(150 + i * 60, 0)).current_health = 500
			weapon.execute()
			await _physics(40)
			_check("stage %d, %s: does damage" % [stage + 1, title], enemies.get_children().any(func(e: Node) -> bool: return e.current_health < 500), true)
	SceneManager.stage_index = 0
	await _fresh_run()
	_check("the first stage starts with nothing", [level_up.visible, player.current_level], [false, 1])

func _add_enemy_scene(path: String, at: Vector2) -> Node2D:
	var enemy: Node2D = load(path).instantiate()
	enemy.position = at
	enemies.add_child(enemy)
	return enemy

func _end_text() -> String:
	var content: Control = main.end_screen.content
	var parts := content.find_children("*", "Label", true, false) + content.find_children("*", "Button", true, false)
	return "\n".join(parts.map(func(c: Control) -> String: return c.text))

func _end_button(text: String) -> Button:
	return main.end_screen.content.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == text)[0]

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
	weapon.set_physics_process(false)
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

# Add a block in the open editor at a position, returning its id.
func _place(type: StringName, at: Vector2) -> StringName:
	editor._add_block(type)
	var block: GraphNode = editor.graph.get_children().filter(func(c: Node) -> bool: return c is GraphNode).back()
	block.position_offset = at
	return block.name

# blocks: id -> type. wires: [from_node, from_port, to_node, to_port].
func _use_program(blocks: Dictionary, wires: Array, number := 1) -> void:
	var program := WeaponProgram.new()
	for id in blocks:
		program.add_node(BlockNode.new(id, blocks[id], {"value": number} if blocks[id] == &"number" else {}))
	for w in wires:
		program.connect_ports(w[0], w[1], w[2], w[3])
	weapon.set_program(program)

# What a data block returns when its inputs are these numbers.
func _evaluate(type: StringName, inputs: Dictionary) -> Variant:
	var program := WeaponProgram.new()
	var block := program.add_node(BlockNode.new(&"block", type))
	for port in inputs:
		program.add_node(BlockNode.new(port, &"number", {"value": inputs[port]}))
		program.connect_ports(port, &"value", &"block", port)
	return BlockInterpreter.new(program, weapon)._eval_data(block, &"")

func _evaluate_logic(type: StringName, a: bool, b: bool) -> bool:
	var program := WeaponProgram.new()
	var block := program.add_node(BlockNode.new(&"block", type))
	program.add_node(BlockNode.new(&"one", &"number", {"value": 1}))
	program.add_node(BlockNode.new(&"two", &"number", {"value": 2}))
	for side in [[&"a", a], [&"b", b]]:
		var id := StringName("test_%s" % side[0])
		program.add_node(BlockNode.new(id, &"greater_than" if side[1] else &"less_than"))
		program.connect_ports(&"two", &"value", id, &"a")
		program.connect_ports(&"one", &"value", id, &"b")
		program.connect_ports(id, &"result", &"block", side[0])
	return BlockInterpreter.new(program, weapon)._eval_data(block, &"")

# On Kill -> Damage Area around the nearest enemy.
func _use_kill_blast_program() -> void:
	_use_program({
		&"hat": &"on_kill", &"blast": &"damage_area", &"pos": &"enemy_position",
		&"near": &"find_nearest_enemy", &"one": &"number",
	}, [
		[&"hat", &"next", &"blast", &"exec"], [&"pos", &"pos", &"blast", &"center"],
		[&"near", &"enemy", &"pos", &"of"], [&"one", &"value", &"blast", &"radius"],
	])

func _press(keycode: Key, shift := false) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = down
		event.shift_pressed = shift
		get_viewport().push_input(event)
	await get_tree().process_frame
