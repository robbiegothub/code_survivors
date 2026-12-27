extends Node

signal upgraded(id: StringName)  # a character upgrade gained a rank

# Autoload. The single source of truth for every block (its editor layout/ports and
# level-up card text) AND the run's progression economy: how many of each block the
# player owns, the Number value cap, and the Big-O compute budget (loop-nest depth).
#
# Blocks are one-time-use: a level-up grant gives +1 of something. The editor palette
# shows how many are still free to place (owned minus how many are already wired in).

# Port "kinds". These double as GraphEdit slot *types*: GraphEdit only wires ports
# of equal kind, so the editor gets type-checking (number->number, enemy->enemy) free.
const KIND_EXEC := 0
const KIND_ENEMY := 1
const KIND_NUMBER := 2
const KIND_BOOL := 3
const KIND_POSITION := 4

# Progression tuning.
const NUMBER_CAP_START := 5         # the Number block can't exceed this at first
const NUMBER_CAP_STEP := 5          # each Number grant raises the cap by this
const COMPLEXITY_TIER_START := 2    # 2 = O(n): a single loop works out of the box; upgrades unlock nesting

# Special grant id (not a block) for the Big-O compute-budget upgrade.
const GRANT_COMPLEXITY := &"upgrade_complexity"
# Special grant id for one more thread.
const GRANT_THREADS := &"upgrade_threads"

const BlockLessons := preload("res://Scripts/block_lessons.gd")
const Upgrades := preload("res://Scripts/upgrades.gd")

# Level-up bundles: which block to add when one can't work alone yet.
const MAX_BUNDLE := 4               # most blocks on one card
const NO_PARTNER := &""             # nothing simple would help; don't offer the block yet
# In order: a block with two inputs gets the first two, e.g. "Enemy Count > Number".
const DEFAULT_SOURCES := {
	KIND_NUMBER: [&"number", &"enemy_count", &"player_health_percent"],
	KIND_BOOL: [&"coin_flip", &"greater_than"],
	KIND_POSITION: [&"player_position"],
}
const DEFAULT_USER := { KIND_NUMBER: &"repeat", KIND_BOOL: &"if", KIND_POSITION: &"damage_area" }
# Needs beyond wiring: at least one block from each list.
const PARTNERS := {
	&"variable": [[&"change_variable", &"set_variable"]],
	&"set_variable": [[&"variable"]],
	&"change_variable": [[&"variable"]],
	&"break": [[&"repeat", &"while"], [&"if"]],
	&"return": [[&"if"]],
}
const WRITES_VARIABLE := [&"set_variable", &"change_variable"]
# These only matter once there are two actions to choose between or split up.
const SECOND_ACTION := { &"on_kill": &"shoot_toward", &"on_take_damage": &"heal_self", &"if": &"shoot_toward" }

const ONE_IS_ENOUGH := [&"try_catch", &"overclock", &"prune", &"transform", &"limit"]  # running these twice changes nothing

const _STARTING_BLOCKS := { &"find_nearest_enemy": 1, &"shoot_toward": 1 }

var _specs: Dictionary = {}      # StringName type -> spec Dictionary
var _owned: Dictionary = {}      # StringName type -> count the player has earned

var _ranks: Dictionary = {}      # character upgrade id -> rank

var number_cap: int = NUMBER_CAP_START
var complexity_tier: int = COMPLEXITY_TIER_START
var stage: int = 0               # the stage being played; later ones add blocks to the offers
var threads: int = 1             # how many branches one output may split into
var _last_offer: Array = []      # card ids from the previous level-up, to avoid repeats

func _ready() -> void:
	_specs = _build_specs()
	reset()

# Reset the economy for a fresh run: start with the default program's blocks only.
func reset() -> void:
	_owned.clear()
	_ranks.clear()
	_last_offer.clear()
	_owned.merge(_STARTING_BLOCKS)
	number_cap = NUMBER_CAP_START
	complexity_tier = COMPLEXITY_TIER_START
	threads = 1

func get_spec(type: StringName) -> Dictionary:
	return _specs.get(type, {})

# Actions are the blocks that take time to run.
func is_action(type: StringName) -> bool:
	return get_spec(type).get("category", &"") == &"verb"

# What the ranks of a character upgrade add up to.
func bonus(id: StringName) -> float:
	return _ranks.get(id, 0) * Upgrades.ALL[id]["step"]

# Up to `count` random blocks and upgrades picked this run, as { title, topic, lesson, picture }.
func get_run_lessons(count: int) -> Array:
	var ids: Array = _ranks.keys()
	for type in _owned:
		if get_owned(type) > _STARTING_BLOCKS.get(type, 0):
			ids.append(type)
	ids.shuffle()
	return ids.slice(0, count).map(func(id: StringName) -> Dictionary: return {
		"title": Upgrades.ALL[id]["title"] if Upgrades.ALL.has(id) else _specs[id]["display_name"],
		"topic": BlockLessons.topic_of(id),
		"lesson": BlockLessons.lesson_of(id),
		"picture": picture_of(id),
	})

# The picture on its card, or its stage's picture until it has one.
func picture_of(id: StringName) -> String:
	var path := "res://Assets/art/cards/%s.svg" % id
	return path if ResourceLoader.exists(path) else "res://Assets/art/stages/%d.svg" % (get_spec(id).get("stage", 0) + 1)

func has_spec(type: StringName) -> bool:
	return _specs.has(type)

# --- Inventory ---

func get_owned(type: StringName) -> int:
	return _owned.get(type, 0)

# Block types the player owns at least one of (for the editor palette). Hat excluded.
func get_owned_types() -> Array:
	var out: Array = []
	for t in _owned:
		if _owned[t] > 0 and t != &"on_fire_tick":
			out.append(t)
	return out

# --- Big-O compute budget ---

# Max loop-nesting depth the interpreter will run. Tier 1 (O(1)) -> 0 (no loops).
func max_loop_depth() -> int:
	return maxi(complexity_tier - 1, 0)

func big_o_label(tier: int) -> String:
	match tier:
		1: return "O(1)"
		2: return "O(n)"
		3: return "O(n²)"   # n squared
		4: return "O(n³)"   # n cubed
		_: return "O(n^%d)" % max(tier - 1, 1)

# --- Level-up grants ---

# Apply a chosen card. Its id is a block type, several joined with "+", or an upgrade. Each block is +1 owned, and a Number also raises the cap.
func apply_grant(id: StringName) -> void:
	if id == GRANT_COMPLEXITY:
		complexity_tier += 1
		return
	if id == GRANT_THREADS:
		threads += 1
		return
	if Upgrades.ALL.has(id):
		_ranks[id] = _ranks.get(id, 0) + 1
		upgraded.emit(id)
		return
	for part in String(id).split("+"):
		var type := StringName(part)
		if not _specs.has(type):
			continue
		_owned[type] = get_owned(type) + 1
		if type == &"number":
			number_cap += NUMBER_CAP_STEP

# Up to `count` random cards. The first two slots go to things that change how you play
# straight away: an action and a character upgrade. Cards come from different topics where
# possible, and every one is usable as soon as it's picked: blocks that need a partner
# come bundled with it.
func get_random_grants(count: int) -> Array:
	var pool := _usable_grants()
	pool.shuffle()
	var picked: Array = []
	var topics := {}
	while picked.size() < count and not pool.is_empty():
		# A new topic matters most, then not repeating the last offer, then the kind.
		var best: Array = []
		var best_cost := INF
		for grant in pool:
			var cost := 0
			if topics.has(BlockLessons.topic_of(grant[0])):
				cost += 4
			if _last_offer.has(_grant_id(grant)):
				cost += 2
			if picked.size() == 0 and not is_action(grant[0]):
				cost += 1
			if picked.size() == 1 and not Upgrades.ALL.has(grant[0]):
				cost += 1
			if cost < best_cost:
				best = grant
				best_cost = cost
		picked.append(best)
		topics[BlockLessons.topic_of(best[0])] = true
		# Drop it, along with the same blocks in another order (A+B and B+A).
		pool = pool.filter(func(g: Array) -> bool: return not _same_blocks(g, best))
	picked.shuffle()
	_last_offer = picked.map(_grant_id)
	return picked.map(_grant_card)

func _same_blocks(a: Array, b: Array) -> bool:
	return a.size() == b.size() and a.all(func(type: StringName) -> bool: return b.has(type))

# Everything worth offering now, each a list of block types or a single upgrade.
func _usable_grants() -> Array:
	var grants: Array = []
	for type in _specs:
		if _specs[type].get("stage", 0) > stage:
			continue
		if type != &"on_fire_tick" and not _is_redundant(type):  # that hat is always present
			var bundle := _bundle_for(type)
			if not bundle.is_empty():
				grants.append(bundle)
	if get_owned(&"repeat") + get_owned(&"while") > max_loop_depth():
		grants.append([GRANT_COMPLEXITY])  # only useful with more loops than can be nested
	if _count_actions([]) > threads:
		grants.append([GRANT_THREADS])     # only useful with an action for the new thread
	for id in Upgrades.ALL:
		if _ranks.get(id, 0) < Upgrades.ALL[id]["max"]:
			grants.append([id])
	return grants

# A second copy that would do nothing: only the first event block of a type runs, a sensor
# with no inputs can already feed any number of blocks, and some actions don't add up.
func _is_redundant(type: StringName) -> bool:
	if get_owned(type) == 0 or type == &"number":
		return false
	if _specs[type]["category"] == &"event" or type in ONE_IS_ENOUGH:
		return true
	return _input_kinds(type).is_empty() and _output_kind(type) != KIND_EXEC

# `type` plus the partners it needs to work with what the player owns, or [] if that
# would take too many.
func _bundle_for(type: StringName) -> Array:
	var bundle: Array = [type]
	var i := 0
	while i < bundle.size():
		for partner in _missing_partners(bundle[i], bundle):
			if partner == NO_PARTNER:
				return []
			if not bundle.has(partner):
				bundle.append(partner)
		if bundle.size() > MAX_BUNDLE:
			return []
		i += 1
	return bundle

# The blocks to add before `type` can do something, given what's owned plus `bundle`.
func _missing_partners(type: StringName, bundle: Array) -> Array:
	var have := bundle.duplicate()
	for owned_type in _owned:
		if _owned[owned_type] > 0 and not have.has(owned_type):
			have.append(owned_type)
	var others := have.filter(func(t: StringName) -> bool: return t != type)
	var missing: Array = []

	# Something has to feed every input. An operator needs a different source for each:
	# comparing a number with itself is pointless.
	var inputs := _input_kinds(type)
	var feeders := others
	if type in WRITES_VARIABLE:  # x starts at 0, so feeding x only from itself keeps it there
		feeders = others.filter(func(t: StringName) -> bool: return t != &"variable")
	for kind in [KIND_ENEMY, KIND_NUMBER, KIND_BOOL, KIND_POSITION]:
		var needed := inputs.count(kind)
		var sources := feeders.filter(func(t: StringName) -> bool: return _output_kind(t) == kind).size()
		for source in DEFAULT_SOURCES.get(kind, []):
			if sources < needed and not have.has(source):
				missing.append(source)
				sources += 1
		if sources < needed:
			missing.append(NO_PARTNER)

	# Something has to use the output.
	var output := _output_kind(type)
	if output != KIND_EXEC and not others.any(func(t: StringName) -> bool: return _input_kinds(t).has(output)):
		missing.append(DEFAULT_USER.get(output, NO_PARTNER))

	for options in PARTNERS.get(type, []):
		if not options.any(func(t: StringName) -> bool: return have.has(t)):
			missing.append(options[0])
	if SECOND_ACTION.has(type) and _count_actions(bundle) < 2:
		missing.append(SECOND_ACTION[type])
	return missing

func _count_actions(bundle: Array) -> int:
	var total := 0
	for type in _specs:
		if is_action(type):
			total += get_owned(type) + bundle.count(type)
	return total

# The kinds of a block's data inputs, one entry per input.
func _input_kinds(type: StringName) -> Array:
	var kinds: Array = []
	for row in _specs[type]["rows"]:
		if not row["left"].is_empty() and row["left"]["kind"] != KIND_EXEC:
			kinds.append(row["left"]["kind"])
	return kinds

# The kind of value a block produces, or KIND_EXEC if it doesn't produce one.
func _output_kind(type: StringName) -> int:
	for row in _specs[type]["rows"]:
		if not row["right"].is_empty() and row["right"]["kind"] != KIND_EXEC:
			return row["right"]["kind"]
	return KIND_EXEC

func _grant_id(grant: Array) -> StringName:
	return StringName("+".join(grant))

func _grant_card(grant: Array) -> Dictionary:
	var type: StringName = grant[0]
	var card := {
		"id": _grant_id(grant),
		"topic": BlockLessons.topic_of(type),
		"lesson": BlockLessons.lesson_of(type),
		"picture": picture_of(type),
	}
	if type == GRANT_COMPLEXITY:
		card["title"] = "Compute Budget +"
		card["description"] = "Lets loops nest one level deeper."
		card["note"] = "%s → %s" % [big_o_label(complexity_tier), big_o_label(complexity_tier + 1)]
		return card

	if type == GRANT_THREADS:
		card["title"] = "Multithreading"
		card["description"] = "Lets an output split into one more branch. Your weapon only waits for the slowest branch."
		card["note"] = "Threads %d → %d" % [threads, threads + 1]
		return card

	if Upgrades.ALL.has(type):
		var rank: int = _ranks.get(type, 0)
		card["title"] = Upgrades.ALL[type]["title"]
		card["description"] = Upgrades.ALL[type]["description"]
		card["note"] = "Works by itself\nRank %d of %d" % [rank + 1, Upgrades.ALL[type]["max"]]
		return card

	card["title"] = _specs[type]["display_name"]
	card["description"] = _specs[type]["description"]
	var notes: Array = []
	if grant.size() > 1:
		var names := grant.slice(1).map(func(t: StringName) -> String: return _specs[t]["display_name"])
		notes.append("Comes with: %s" % ", ".join(names))
	if get_owned(type) > 0:
		notes.append("You own %d" % get_owned(type))
	if grant.has(&"number"):
		notes.append("Number cap %d → %d" % [number_cap, number_cap + NUMBER_CAP_STEP])
	card["note"] = "\n".join(notes)
	return card

func port_color(kind: int) -> Color:
	match kind:
		KIND_EXEC: return Color(1, 1, 1)            # white  - control flow
		KIND_ENEMY: return Color(0.95, 0.45, 0.45)  # red    - enemy reference
		KIND_NUMBER: return Color(0.5, 0.9, 0.55)   # green  - number
		KIND_BOOL: return Color(0.75, 0.55, 1.0)    # purple - boolean
		KIND_POSITION: return Color(1.0, 0.7, 0.2)  # orange - position (Vector2)
		_: return Color(0.7, 0.7, 0.7)

# === The catalog ===
# Each row: { label, left, right, widget? }. left/right are {} (no port) or
# { name, kind }. A port's index on its side is its order among the enabled ports
# on that side -- exactly how GraphEdit numbers slots.
func _build_specs() -> Dictionary:
	var exec_in := { "name": &"exec", "kind": KIND_EXEC }
	var exec_out := { "name": &"next", "kind": KIND_EXEC }

	return {
		# --- Starters: always available, mirror the default weapon program ---
		&"on_fire_tick": {
			"display_name": "On Fire Tick",
			"description": "Runs every time the weapon fires. Each action after the first makes the next shot take a little longer.",
			"category": &"event", "starter": true, "deletable": false,
			"rows": [
				{ "label": "start  ▶", "left": {}, "right": exec_out },
			],
		},
		&"find_nearest_enemy": {
			"display_name": "Find Nearest Enemy",
			"description": "Returns the closest living enemy.",
			"category": &"sensor", "starter": true, "deletable": true,
			"rows": [
				{ "label": "enemy  ▶", "left": {}, "right": { "name": &"enemy", "kind": KIND_ENEMY } },
			],
		},
		&"shoot_toward": {
			"display_name": "Shoot Toward",
			"description": "Fires a projectile at the target enemy.",
			"category": &"verb", "starter": true, "deletable": true,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
				{ "label": "target", "left": { "name": &"target", "kind": KIND_ENEMY }, "right": {} },
			],
		},

		# --- Values & operators ---
		&"number": {
			"display_name": "Number",
			"description": "A constant number you can plug into other blocks.",
			"category": &"value", "starter": false, "deletable": true,
			"rows": [
				{ "label": "value", "widget": "int_value", "left": {}, "right": { "name": &"value", "kind": KIND_NUMBER } },
			],
		},
		&"greater_than": {
			"display_name": "A > B",
			"description": "True when A is greater than B.",
			"category": &"operator", "starter": false, "deletable": true,
			"rows": [
				{ "label": "a", "left": { "name": &"a", "kind": KIND_NUMBER }, "right": { "name": &"result", "kind": KIND_BOOL } },
				{ "label": "b", "left": { "name": &"b", "kind": KIND_NUMBER }, "right": {} },
			],
		},
		&"less_than": {
			"display_name": "A < B",
			"description": "True when A is less than B.",
			"category": &"operator", "starter": false, "deletable": true,
			"rows": [
				{ "label": "a", "left": { "name": &"a", "kind": KIND_NUMBER }, "right": { "name": &"result", "kind": KIND_BOOL } },
				{ "label": "b", "left": { "name": &"b", "kind": KIND_NUMBER }, "right": {} },
			],
		},

		# --- Control flow (needs the interpreter's body-execution support) ---
		&"repeat": {
			"display_name": "Repeat (for)",
			"description": "Runs the body N times, up to your Number cap.",
			"category": &"control", "starter": false, "deletable": true,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
				{ "label": "times", "left": { "name": &"times", "kind": KIND_NUMBER }, "right": {} },
				{ "label": "body  ▶", "left": {}, "right": { "name": &"body", "kind": KIND_EXEC } },
			],
		},
		&"if": {
			"display_name": "If / Else",
			"description": "Runs 'then' when the condition is true, otherwise 'else'.",
			"category": &"control", "starter": false, "deletable": true,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
				{ "label": "cond", "left": { "name": &"cond", "kind": KIND_BOOL }, "right": {} },
				{ "label": "then  ▶", "left": {}, "right": { "name": &"body", "kind": KIND_EXEC } },
				{ "label": "else  ▶", "left": {}, "right": { "name": &"else", "kind": KIND_EXEC } },
			],
		},
		&"while": {
			"display_name": "While",
			"description": "Repeats the body while the condition is true, up to your Number cap. Costs compute budget like a loop.",
			"category": &"control", "starter": false, "deletable": true,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
				{ "label": "cond", "left": { "name": &"cond", "kind": KIND_BOOL }, "right": {} },
				{ "label": "body  ▶", "left": {}, "right": { "name": &"body", "kind": KIND_EXEC } },
			],
		},
		&"break": {
			"display_name": "Break",
			"description": "Exit the current loop immediately.",
			"category": &"control", "starter": false, "deletable": true,
			"rows": [
				{ "label": "break", "left": exec_in, "right": {} },
			],
		},
		&"return": {
			"display_name": "Return",
			"description": "Stop here: nothing after this runs for this event. Other branches still finish.",
			"category": &"control", "starter": false, "deletable": true,
			"rows": [
				{ "label": "return", "left": exec_in, "right": {} },
			],
		},

		# --- Sensors ---
		&"enemy_count": {
			"display_name": "Enemy Count",
			"description": "How many enemies are currently alive.",
			"category": &"sensor", "starter": false, "deletable": true,
			"rows": [
				{ "label": "count  ▶", "left": {}, "right": { "name": &"count", "kind": KIND_NUMBER } },
			],
		},
		&"player_health_percent": {
			"display_name": "Health %",
			"description": "Your current health from 0 to 100.",
			"category": &"sensor", "starter": false, "deletable": true,
			"rows": [
				{ "label": "percent  ▶", "left": {}, "right": { "name": &"percent", "kind": KIND_NUMBER } },
			],
		},
		&"closest_enemy_distance": {
			"display_name": "Nearest Distance",
			"description": "Distance to the nearest enemy.",
			"category": &"sensor", "starter": false, "deletable": true,
			"rows": [
				{ "label": "distance  ▶", "left": {}, "right": { "name": &"distance", "kind": KIND_NUMBER } },
			],
		},
		&"random_enemy": {
			"display_name": "Random Enemy",
			"description": "Returns a random living enemy.",
			"category": &"sensor", "starter": false, "deletable": true,
			"rows": [
				{ "label": "enemy  ▶", "left": {}, "right": { "name": &"enemy", "kind": KIND_ENEMY } },
			],
		},

		# --- Event hats: alternate program entry points ---
		&"on_kill": {
			"display_name": "On Kill",
			"description": "Runs the moment you kill an enemy.",
			"category": &"event", "starter": false, "deletable": true,
			"rows": [
				{ "label": "on kill  ▶", "left": {}, "right": exec_out },
			],
		},
		&"on_take_damage": {
			"display_name": "On Take Damage",
			"description": "Runs when an enemy damages you. An emergency heal here can save you.",
			"category": &"event", "starter": false, "deletable": true,
			"rows": [
				{ "label": "on hit  ▶", "left": {}, "right": exec_out },
			],
		},

		# --- Position sensors (feed Damage Area) ---
		&"player_position": {
			"display_name": "Player Position",
			"description": "Your current location.",
			"category": &"sensor", "starter": false, "deletable": true,
			"rows": [
				{ "label": "pos  ▶", "left": {}, "right": { "name": &"pos", "kind": KIND_POSITION } },
			],
		},
		&"enemy_position": {
			"display_name": "Enemy Position",
			"description": "The location of an enemy.",
			"category": &"sensor", "starter": false, "deletable": true,
			"rows": [
				{ "label": "of → pos", "left": { "name": &"of", "kind": KIND_ENEMY }, "right": { "name": &"pos", "kind": KIND_POSITION } },
			],
		},

		# --- Verbs ---
		&"heal_self": {
			"display_name": "Heal Self",
			"description": "Heal yourself by an amount.",
			"category": &"verb", "starter": false, "deletable": true,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
				{ "label": "amount", "left": { "name": &"amount", "kind": KIND_NUMBER }, "right": {} },
			],
		},
		&"boost_damage": {
			"display_name": "Boost Damage",
			"description": "Increase this event's shot AND area damage by a percent. Boosts stack.",
			"category": &"verb", "starter": false, "deletable": true,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
				{ "label": "percent", "left": { "name": &"percent", "kind": KIND_NUMBER }, "right": {} },
			],
		},
		&"pierce": {
			"display_name": "Pierce",
			"description": "Shots fired this event pass through N extra enemies.",
			"category": &"verb", "starter": false, "deletable": true,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
				{ "label": "times", "left": { "name": &"times", "kind": KIND_NUMBER }, "right": {} },
			],
		},
		&"damage_area": {
			"display_name": "Damage Area",
			"description": "Damage every enemy near a position. Radius scales with the number.",
			"category": &"verb", "starter": false, "deletable": true,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
				{ "label": "center", "left": { "name": &"center", "kind": KIND_POSITION }, "right": {} },
				{ "label": "radius", "left": { "name": &"radius", "kind": KIND_NUMBER }, "right": {} },
			],
		},

		# --- Coding: memory, arithmetic and logic ---
		&"variable": {
			"display_name": "Variable x",
			"description": "The value stored in x. It lasts for the whole run and starts at 0.",
			"category": &"value", "starter": false, "deletable": true,
			"rows": [
				{ "label": "x  ▶", "left": {}, "right": { "name": &"value", "kind": KIND_NUMBER } },
			],
		},
		&"set_variable": {
			"display_name": "Set x",
			"description": "Store a number in x.",
			"category": &"value", "starter": false, "deletable": true,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
				{ "label": "value", "left": { "name": &"value", "kind": KIND_NUMBER }, "right": {} },
			],
		},
		&"change_variable": {
			"display_name": "Add to x",
			"description": "Add a number to x. x stays between -100 and 100.",
			"category": &"value", "starter": false, "deletable": true,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
				{ "label": "amount", "left": { "name": &"amount", "kind": KIND_NUMBER }, "right": {} },
			],
		},
		&"add": {
			"display_name": "A + B",
			"description": "Adds two numbers. The result stops at 100.",
			"category": &"operator", "starter": false, "deletable": true,
			"rows": [
				{ "label": "a", "left": { "name": &"a", "kind": KIND_NUMBER }, "right": { "name": &"result", "kind": KIND_NUMBER } },
				{ "label": "b", "left": { "name": &"b", "kind": KIND_NUMBER }, "right": {} },
			],
		},
		&"multiply": {
			"display_name": "A × B",
			"description": "Multiplies two numbers. The result stops at 100.",
			"category": &"operator", "starter": false, "deletable": true,
			"rows": [
				{ "label": "a", "left": { "name": &"a", "kind": KIND_NUMBER }, "right": { "name": &"result", "kind": KIND_NUMBER } },
				{ "label": "b", "left": { "name": &"b", "kind": KIND_NUMBER }, "right": {} },
			],
		},
		&"and": {
			"display_name": "A and B",
			"description": "True when both sides are true.",
			"category": &"operator", "starter": false, "deletable": true,
			"rows": [
				{ "label": "a", "left": { "name": &"a", "kind": KIND_BOOL }, "right": { "name": &"result", "kind": KIND_BOOL } },
				{ "label": "b", "left": { "name": &"b", "kind": KIND_BOOL }, "right": {} },
			],
		},
		&"or": {
			"display_name": "A or B",
			"description": "True when at least one side is true.",
			"category": &"operator", "starter": false, "deletable": true,
			"rows": [
				{ "label": "a", "left": { "name": &"a", "kind": KIND_BOOL }, "right": { "name": &"result", "kind": KIND_BOOL } },
				{ "label": "b", "left": { "name": &"b", "kind": KIND_BOOL }, "right": {} },
			],
		},
		&"not": {
			"display_name": "Not",
			"description": "Turns true into false, and false into true.",
			"category": &"operator", "starter": false, "deletable": true,
			"rows": [
				{ "label": "a", "left": { "name": &"a", "kind": KIND_BOOL }, "right": { "name": &"result", "kind": KIND_BOOL } },
			],
		},

		# --- Data science: pick out the smallest and largest ---
		&"weakest_enemy": {
			"display_name": "Weakest Enemy",
			"description": "Returns the enemy with the least health.",
			"category": &"sensor", "starter": false, "deletable": true,
			"rows": [
				{ "label": "enemy  ▶", "left": {}, "right": { "name": &"enemy", "kind": KIND_ENEMY } },
			],
		},
		&"strongest_enemy": {
			"display_name": "Strongest Enemy",
			"description": "Returns the enemy with the most health.",
			"category": &"sensor", "starter": false, "deletable": true,
			"rows": [
				{ "label": "enemy  ▶", "left": {}, "right": { "name": &"enemy", "kind": KIND_ENEMY } },
			],
		},

		# --- Statistics ---
		&"coin_flip": {
			"display_name": "Coin Flip",
			"description": "True half the time.",
			"category": &"sensor", "starter": false, "deletable": true,
			"rows": [
				{ "label": "heads  ▶", "left": {}, "right": { "name": &"heads", "kind": KIND_BOOL } },
			],
		},
		&"one_in_n": {
			"display_name": "1 in N Chance",
			"description": "True about once in every N tries.",
			"category": &"sensor", "starter": false, "deletable": true,
			"rows": [
				{ "label": "n", "left": { "name": &"n", "kind": KIND_NUMBER }, "right": { "name": &"result", "kind": KIND_BOOL } },
			],
		},
		&"average_distance": {
			"display_name": "Average Distance",
			"description": "The average distance from you to every enemy.",
			"category": &"sensor", "starter": false, "deletable": true,
			"rows": [
				{ "label": "mean  ▶", "left": {}, "right": { "name": &"mean", "kind": KIND_NUMBER } },
			],
		},
		&"average_position": {
			"display_name": "Average Position",
			"description": "The middle point of all enemies.",
			"category": &"sensor", "starter": false, "deletable": true,
			"rows": [
				{ "label": "pos  ▶", "left": {}, "right": { "name": &"pos", "kind": KIND_POSITION } },
			],
		},
		&"outlier_enemy": {
			"display_name": "Outlier Enemy",
			"description": "Returns the enemy farthest from the rest of the group.",
			"category": &"sensor", "starter": false, "deletable": true,
			"rows": [
				{ "label": "enemy  ▶", "left": {}, "right": { "name": &"enemy", "kind": KIND_ENEMY } },
			],
		},

		# --- More actions: no inputs, or just a target ---
		&"broadcast": {
			"display_name": "Broadcast",
			"description": "Fires 8 small shots in every direction.",
			"category": &"verb", "starter": false, "deletable": true,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
			],
		},
		&"linked_list": {
			"display_name": "Linked List",
			"description": "Hits an enemy, then jumps to the next closest, up to 4 enemies.",
			"category": &"verb", "starter": false, "deletable": true,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
				{ "label": "target", "left": { "name": &"target", "kind": KIND_ENEMY }, "right": {} },
			],
		},
		&"recursion": {
			"display_name": "Recursive Shot",
			"description": "A shot that splits in two when it hits. Those split once more.",
			"category": &"verb", "starter": false, "deletable": true,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
				{ "label": "target", "left": { "name": &"target", "kind": KIND_ENEMY }, "right": {} },
			],
		},
		&"background_bot": {
			"display_name": "Background Bot",
			"description": "Drops a bot that shoots by itself for 8 seconds. Up to 3 at once.",
			"category": &"verb", "starter": false, "deletable": true,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
			],
		},
		&"breakpoint": {
			"display_name": "Breakpoint",
			"description": "Drops a mine at your feet that explodes when an enemy reaches it. Up to 5 at once.",
			"category": &"verb", "starter": false, "deletable": true,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
			],
		},
		&"memory_leak": {
			"display_name": "Memory Leak",
			"description": "Drains an enemy's health for 5 seconds. Total damage is twice a normal shot.",
			"category": &"verb", "starter": false, "deletable": true,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
				{ "label": "target", "left": { "name": &"target", "kind": KIND_ENEMY }, "right": {} },
			],
		},
		&"sleep": {
			"display_name": "Sleep",
			"description": "Freezes an enemy and everything close to it for 1.5 seconds. Bosses are immune.",
			"category": &"verb", "starter": false, "deletable": true,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
				{ "label": "target", "left": { "name": &"target", "kind": KIND_ENEMY }, "right": {} },
			],
		},
		&"try_catch": {
			"display_name": "Try / Catch",
			"description": "Gives you a shield that blocks one hit. It takes 5 seconds to recharge.",
			"category": &"verb", "starter": false, "deletable": true,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
			],
		},
		&"overclock": {
			"display_name": "Overclock",
			"description": "You move 40% faster for 2 seconds.",
			"category": &"verb", "starter": false, "deletable": true,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
			],
		},
		&"filter_nearby": {
			"display_name": "Filter Nearby",
			"description": "Pushes away every enemy close to you, with a little damage.",
			"category": &"verb", "starter": false, "deletable": true,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
			],
		},
		&"group_by": {
			"display_name": "Group By",
			"description": "Pulls the biggest crowd of enemies closer together.",
			"category": &"verb", "starter": false, "deletable": true,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
			],
		},
		&"top_three": {
			"display_name": "Top 3",
			"description": "Hits the 3 enemies with the most health.",
			"category": &"verb", "starter": false, "deletable": true,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
			],
		},
		&"monte_carlo": {
			"display_name": "Monte Carlo",
			"description": "Sets off 6 small explosions at random places around you.",
			"category": &"verb", "starter": false, "deletable": true,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
			],
		},
		&"bell_curve": {
			"display_name": "Bell Curve",
			"description": "Fires 5 shots that land mostly near the target, with a few going wide.",
			"category": &"verb", "starter": false, "deletable": true,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
				{ "label": "target", "left": { "name": &"target", "kind": KIND_ENEMY }, "right": {} },
			],
		},
		&"gradient_shot": {
			"display_name": "Gradient Shot",
			"description": "A strong shot that keeps turning towards its target.",
			"category": &"verb", "starter": false, "deletable": true,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
				{ "label": "target", "left": { "name": &"target", "kind": KIND_ENEMY }, "right": {} },
			],
		},
		&"prune": {
			"display_name": "Prune",
			"description": "Removes every nearby enemy that's below 30% health, except bosses.",
			"category": &"verb", "starter": false, "deletable": true,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
			],
		},
		&"regression_line": {
			"display_name": "Regression Line",
			"description": "Fires a beam along the line that best fits all nearby enemies.",
			"category": &"verb", "starter": false, "deletable": true,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
			],
		},

		# --- Algorithms: offered from the second stage on ---
		&"sort": {
			"display_name": "Sort",
			"description": "Hits up to 5 nearby enemies from weakest to strongest. Each hit is harder than the last.",
			"category": &"verb", "starter": false, "deletable": true, "stage": 1,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
			],
		},
		&"binary_search": {
			"display_name": "Binary Search",
			"description": "Halves the health of the enemy with the most health. Bosses just take a strong hit.",
			"category": &"verb", "starter": false, "deletable": true, "stage": 1,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
			],
		},
		&"hash_table": {
			"display_name": "Hash Table",
			"description": "Hits an enemy instantly, wherever it is. Nothing can block it.",
			"category": &"verb", "starter": false, "deletable": true, "stage": 1,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
				{ "label": "target", "left": { "name": &"target", "kind": KIND_ENEMY }, "right": {} },
			],
		},
		&"shortest_path": {
			"display_name": "Shortest Path",
			"description": "Lightning takes the quickest route through the crowd to a far enemy, hitting everything on the way.",
			"category": &"verb", "starter": false, "deletable": true, "stage": 1,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
			],
		},

		# --- Linear algebra: offered from the third stage on ---
		&"projection": {
			"display_name": "Projection",
			"description": "Squashes nearby enemies onto the line from you to the target, and hurts them. Bosses don't move.",
			"category": &"verb", "starter": false, "deletable": true, "stage": 2,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
				{ "label": "target", "left": { "name": &"target", "kind": KIND_ENEMY }, "right": {} },
			],
		},
		&"transform": {
			"display_name": "Transform",
			"description": "Turns all your shots in the air towards the enemies closest to them.",
			"category": &"verb", "starter": false, "deletable": true, "stage": 2,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
			],
		},
		&"scale": {
			"display_name": "Scale",
			"description": "Makes the shots after it twice as big and twice as fast.",
			"category": &"verb", "starter": false, "deletable": true, "stage": 2,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
			],
		},
		&"dot_product": {
			"display_name": "Dot Product",
			"description": "1 if an enemy is straight ahead of where you're moving, 0 if it's beside you, -1 if it's behind.",
			"category": &"sensor", "starter": false, "deletable": true, "stage": 2,
			"rows": [
				{ "label": "enemy          value", "left": { "name": &"of", "kind": KIND_ENEMY }, "right": { "name": &"value", "kind": KIND_NUMBER } },
			],
		},

		# --- Calculus: offered from the fourth stage on ---
		&"integral": {
			"display_name": "Integral",
			"description": "Adds up all the damage you do, then releases 10% of it as one blast around you.",
			"category": &"verb", "starter": false, "deletable": true, "stage": 3,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
			],
		},
		&"taylor_series": {
			"display_name": "Taylor Series",
			"description": "Fires 5 shots at an enemy. Each one is closer to the target and stronger than the last.",
			"category": &"verb", "starter": false, "deletable": true, "stage": 3,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
				{ "label": "target", "left": { "name": &"target", "kind": KIND_ENEMY }, "right": {} },
			],
		},
		&"limit": {
			"display_name": "Limit",
			"description": "For 2 seconds, enemies get slower the closer they are to you. Bosses don't slow down.",
			"category": &"verb", "starter": false, "deletable": true, "stage": 3,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
			],
		},
		&"rate_of_change": {
			"display_name": "Rate of Change",
			"description": "How many more enemies there are than 3 seconds ago. Below 0 if there are fewer.",
			"category": &"sensor", "starter": false, "deletable": true, "stage": 3,
			"rows": [
				{ "label": "value  ▶", "left": {}, "right": { "name": &"value", "kind": KIND_NUMBER } },
			],
		},

		# --- Machine learning ---
		&"cluster_center": {
			"display_name": "Cluster Center",
			"description": "The middle of the most crowded group of enemies.",
			"category": &"sensor", "starter": false, "deletable": true,
			"rows": [
				{ "label": "pos  ▶", "left": {}, "right": { "name": &"pos", "kind": KIND_POSITION } },
			],
		},
		&"shoot_k_nearest": {
			"display_name": "Shoot K Nearest",
			"description": "Fires one shot at each of the K closest enemies, up to your Number cap.",
			"category": &"verb", "starter": false, "deletable": true,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
				{ "label": "k", "left": { "name": &"k", "kind": KIND_NUMBER }, "right": {} },
			],
		},
		&"train": {
			"display_name": "Train",
			"description": "Your weapon learns a little each time this runs, up to double damage.",
			"category": &"verb", "starter": false, "deletable": true,
			"rows": [
				{ "label": "exec          next", "left": exec_in, "right": exec_out },
			],
		},
		&"perceptron": {
			"display_name": "Perceptron",
			"description": "True when A + B is more than the threshold.",
			"category": &"operator", "starter": false, "deletable": true,
			"rows": [
				{ "label": "a", "left": { "name": &"a", "kind": KIND_NUMBER }, "right": { "name": &"result", "kind": KIND_BOOL } },
				{ "label": "b", "left": { "name": &"b", "kind": KIND_NUMBER }, "right": {} },
				{ "label": "threshold", "left": { "name": &"threshold", "kind": KIND_NUMBER }, "right": {} },
			],
		},
	}
