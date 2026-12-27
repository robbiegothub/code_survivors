extends RefCounted
class_name BlockInterpreter

# Runs a WeaponProgram each fire tick. Walks execution wires from the hat block,
# resolves each statement's data inputs on demand, and dispatches to the
# WeaponController's op_* primitives. Control-flow blocks (repeat/if) run nested
# bodies via _run_branches. No game logic lives here -- only the wiring.

const MAX_STEPS := 2000      # total statements per tick; bounds loops/recursion so we never hang the frame
const MAX_AMOUNT := 1000.0   # largest quantity any action accepts
const MAX_RESULT := 100.0    # arithmetic and x stay within +/- this
const MAX_DATA_DEPTH := 64   # guard against a pathological data graph
const MAX_DATA_READS := 10000  # total values worked out per tick; any more read as unwired
const RANDOM_TYPES := [&"random_enemy", &"coin_flip", &"one_in_n"]  # a new answer on every read

# Control-flow signal raised by break/return and consumed up the call stack.
const FLOW_NONE := 0
const FLOW_BREAK := 1   # exit the nearest enclosing loop
const FLOW_RETURN := 2  # stop the whole event program

# Big-O compute budget: the deepest a loop may nest before the budget is exceeded.
# Set each tick from the player's complexity tier. 0 = O(1), loops don't run.
var max_loop_depth: int = 99

# Most times one loop may run its body. Conditions rarely change mid-event (shots land
# later) and sensors or arithmetic can feed a Repeat large counts, so uncapped loops
# could fire ~1000 shots at once. Set each event from the player's Number cap.
var max_loop_iterations: int = MAX_STEPS

var _program: WeaponProgram
var _wc: WeaponController
var _steps := 0
var _data_depth := 0
var _data_reads := 0
var _random_reads := 0
var _known_values := {}  # node id -> value, while resolving one input of a statement
var _loop_depth := 0
var _flow := FLOW_NONE
var _actions := 0  # actions done so far on this thread, i.e. how long it has taken

func _init(program: WeaponProgram, weapon_controller: WeaponController) -> void:
	_program = program
	_wc = weapon_controller

# Run the chain hanging off the hat for `event_type` (e.g. the fire tick, a kill,
# taking damage). Does nothing if the program has no hat for that event. Returns how many
# actions the slowest thread did, which is how long the program takes.
func run(event_type: StringName = &"on_fire_tick") -> int:
	if _program == null:
		return 0
	var hat := _program.find_hat(event_type)
	if hat == null:
		return 0
	_steps = 0
	_data_reads = 0
	_loop_depth = 0
	_flow = FLOW_NONE
	_actions = 0
	_run_branches(_program.get_exec_targets(hat.id, &"next"))
	return _actions

# Walk a chain of statements via their &"next" exec wires until it runs out, or until
# a break/return interrupts the flow.
func _run_sequence(start: BlockNode) -> void:
	var current := start
	while current != null and _steps < MAX_STEPS:
		_steps += 1
		_run_statement(current)
		if _flow != FLOW_NONE:  # break/return interrupts this sequence
			return
		var next := _program.get_exec_targets(current.id, &"next")
		if next.size() > 1:
			_run_branches(next)
			return
		current = null if next.is_empty() else next[0]

# Run the chain wired to a port. Several chains are threads that run side by side: each
# starts from the same boosts, can't affect the others, and only the slowest one counts
# towards the time taken. A break or return stops its own thread, then carries on up.
func _run_branches(starts: Array[BlockNode]) -> void:
	if starts.size() == 1:
		_run_sequence(starts[0])
		return
	var actions_before := _actions
	var modifiers := _wc.get_modifiers()
	var slowest := _actions
	var strongest_flow := FLOW_NONE
	for start in starts:
		_actions = actions_before
		_flow = FLOW_NONE
		_wc.set_modifiers(modifiers)
		_run_sequence(start)
		slowest = maxi(slowest, _actions)
		strongest_flow = maxi(strongest_flow, _flow)
	_actions = slowest
	_flow = strongest_flow
	_wc.set_modifiers(modifiers)

func _run_statement(node: BlockNode) -> void:
	if BlockCatalog.is_action(node.type):
		_actions += 1
		_wc.action_ran.emit(node.type, _actions)
	match node.type:
		&"shoot_toward":
			var target: Variant = _resolve_input(node, &"target")
			if target is Node2D:  # nothing wired or no enemy -> no-op
				_wc.op_shoot_at(target as Node2D)
		&"heal_self":
			_wc.op_heal_self(int(_resolve_amount(node, &"amount")))
		&"boost_damage":
			_wc.op_boost_damage(_resolve_amount(node, &"percent"))
		&"pierce":
			_wc.op_pierce(int(_resolve_amount(node, &"times")))
		&"damage_area":
			var center: Variant = _resolve_input(node, &"center")
			if center is Vector2:
				_wc.op_damage_area(center as Vector2, _resolve_amount(node, &"radius"))
		&"shoot_k_nearest":
			_wc.op_shoot_k_nearest(mini(int(_resolve_amount(node, &"k")), max_loop_iterations))
		&"train":
			_wc.op_train()
		# Actions that only need a target.
		&"linked_list", &"recursion", &"memory_leak", &"sleep", &"bell_curve", &"gradient_shot", &"hash_table", &"projection", &"taylor_series":
			var enemy: Variant = _resolve_input(node, &"target")
			if enemy is Node2D:
				_wc.call("op_%s" % node.type, enemy)
		# Actions with no inputs.
		&"broadcast", &"background_bot", &"breakpoint", &"try_catch", &"overclock", &"filter_nearby", &"group_by", &"top_three", &"monte_carlo", &"prune", &"regression_line", &"sort", &"binary_search", &"shortest_path", &"transform", &"scale", &"integral", &"limit":
			_wc.call("op_%s" % node.type)
		&"set_variable":
			_wc.op_set_variable(_resolve_number(node, &"value"))
		&"change_variable":
			_wc.op_set_variable(_wc.variable + _resolve_number(node, &"amount"))
		&"repeat":
			# Over the Big-O compute budget? This loop is too deeply nested to run.
			if _loop_depth >= max_loop_depth:
				return
			var times := mini(int(_resolve_amount(node, &"times")), max_loop_iterations)
			var body := _program.get_exec_targets(node.id, &"body")
			_loop_depth += 1
			for i in times:
				if _steps >= MAX_STEPS:
					break
				_steps += 1  # count the loop iteration itself, so empty bodies still cost budget
				_run_branches(body)
				if _flow == FLOW_BREAK:
					_flow = FLOW_NONE  # this loop consumes the break
					break
				if _flow == FLOW_RETURN:
					break              # return keeps propagating up
			_loop_depth -= 1
		&"while":
			if _loop_depth >= max_loop_depth:
				return
			var body := _program.get_exec_targets(node.id, &"body")
			_loop_depth += 1
			var iterations := 0
			while iterations < max_loop_iterations and _resolve_bool(node, &"cond"):
				if _steps >= MAX_STEPS:
					break
				iterations += 1
				_steps += 1
				_run_branches(body)
				if _flow == FLOW_BREAK:
					_flow = FLOW_NONE
					break
				if _flow == FLOW_RETURN:
					break
			_loop_depth -= 1
		&"if":
			# 'then' when the condition holds, otherwise 'else' (either may be unwired).
			if _resolve_bool(node, &"cond"):
				_run_branches(_program.get_exec_targets(node.id, &"body"))
			else:
				_run_branches(_program.get_exec_targets(node.id, &"else"))
		&"break":
			_flow = FLOW_BREAK
		&"return":
			_flow = FLOW_RETURN
		_:
			push_warning("BlockInterpreter: unknown statement '%s'" % node.type)

# === Data evaluation ===

# Resolve the value feeding a node's data input port, or null if nothing is wired.
func _resolve_input(node: BlockNode, input_port: StringName) -> Variant:
	var source := _program.get_data_source(node.id, input_port)
	if source.is_empty():
		return null
	return _eval_data(source["node"], source["port"])

# One output can feed both inputs of the next block, so working out every read again would
# double the work with each block in a chain. Nothing changes while a statement's input is
# being resolved, so each value is worked out once, unless chance plays a part in it.
func _eval_data(node: BlockNode, out_port: StringName) -> Variant:
	if _data_depth == 0:
		_known_values.clear()
	elif _known_values.has(node.id):
		return _known_values[node.id]
	if _data_depth >= MAX_DATA_DEPTH or _data_reads >= MAX_DATA_READS:
		return null
	_data_reads += 1
	var random_before := _random_reads
	if node.type in RANDOM_TYPES:
		_random_reads += 1
	_data_depth += 1
	var result: Variant = _eval_data_inner(node, out_port)
	_data_depth -= 1
	if _random_reads == random_before:
		_known_values[node.id] = result
	return result

func _eval_data_inner(node: BlockNode, _out_port: StringName) -> Variant:
	match node.type:
		&"find_nearest_enemy":
			return _wc.op_find_nearest_enemy()
		&"random_enemy":
			return _wc.op_random_enemy()
		&"enemy_count":
			return _wc.op_enemy_count()
		&"player_health_percent":
			return _wc.op_player_health_percent()
		&"closest_enemy_distance":
			return _wc.op_closest_enemy_distance()
		&"player_position":
			return _wc.op_player_position()
		&"enemy_position":
			return _wc.op_enemy_position(_resolve_input(node, &"of") as Node2D)
		&"rate_of_change":
			return _wc.op_rate_of_change()
		&"dot_product":
			return _wc.op_dot_product(_resolve_input(node, &"of") as Node2D)
		&"weakest_enemy":
			return _wc.op_enemy_by_health(false)
		&"strongest_enemy":
			return _wc.op_enemy_by_health(true)
		&"outlier_enemy":
			return _wc.op_outlier_enemy()
		&"average_distance":
			return _wc.op_average_distance()
		&"average_position":
			return _wc.op_average_position()
		&"cluster_center":
			return _wc.op_cluster_center()
		&"coin_flip":
			return randf() < 0.5
		&"one_in_n":
			return randf() * maxf(_resolve_amount(node, &"n"), 1.0) < 1.0
		&"variable":
			return _wc.variable
		&"number":
			return node.params.get("value", 0)
		&"greater_than":
			return _resolve_number(node, &"a") > _resolve_number(node, &"b")
		&"less_than":
			return _resolve_number(node, &"a") < _resolve_number(node, &"b")
		&"add":
			return _limit_result(_resolve_number(node, &"a") + _resolve_number(node, &"b"))
		&"multiply":
			return _limit_result(_resolve_number(node, &"a") * _resolve_number(node, &"b"))
		&"perceptron":
			return _resolve_number(node, &"a") + _resolve_number(node, &"b") > _resolve_number(node, &"threshold")
		&"and":
			return _resolve_bool(node, &"a") and _resolve_bool(node, &"b")
		&"or":
			return _resolve_bool(node, &"a") or _resolve_bool(node, &"b")
		&"not":
			return not _resolve_bool(node, &"a")
		_:
			push_warning("BlockInterpreter: unknown data node '%s'" % node.type)
			return null

# Typed convenience wrappers with safe defaults for unwired inputs.
func _resolve_number(node: BlockNode, port: StringName) -> float:
	var v: Variant = _resolve_input(node, port)
	return float(v) if v != null else 0.0

# A number used as a quantity. Never negative, and safe to turn into an int: distances
# are infinite when there are no enemies.
func _resolve_amount(node: BlockNode, port: StringName) -> float:
	return clampf(_resolve_number(node, port), 0.0, MAX_AMOUNT)

# Keep arithmetic from snowballing past what the sensors can produce.
func _limit_result(value: float) -> float:
	return 0.0 if is_nan(value) else clampf(value, -MAX_RESULT, MAX_RESULT)

func _resolve_bool(node: BlockNode, port: StringName) -> bool:
	var v: Variant = _resolve_input(node, port)
	return bool(v) if v != null else false
