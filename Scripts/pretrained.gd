extends RefCounted

# Ready-made builds for starting a run at a later stage, worth about what a run carried
# there would have. Each one is also an example of a well-organised program.
#
# picture: the block whose card picture it borrows.
# blocks: id -> [type, x, y] or [type, x, y, number]. wires: "from.port > to.port".
# Everything in the program is granted, along with the upgrades listed (id -> ranks).

# By stage index. From the third stage on, models come fine-tuned: the same programs, with
# the first part of "tuned" added for the third stage, the second part too for the fourth...
const START_LEVELS := [1, 30, 46, 58]

const MODELS := {
	&"model_ensemble": {
		"title": "Ensemble",
		"picture": &"broadcast",
		"topic": &"ml",
		"description": "Many small shots, in every direction and at every range.",
		"lesson": "An ensemble combines many weak models into one strong one.",
		"blocks": {
			&"near": [&"find_nearest_enemy", 20, 330],
			&"broadcast": [&"broadcast", 330, 60], &"recursion": [&"recursion", 540, 60], &"train": [&"train", 760, 60],
			&"bell": [&"bell_curve", 330, 210], &"shoot": [&"shoot_toward", 540, 210], &"monte": [&"monte_carlo", 760, 210],
			&"gradient": [&"gradient_shot", 330, 360], &"broadcast_2": [&"broadcast", 540, 360],
		},
		"wires": [
			"hat.next > broadcast.exec", "broadcast.next > recursion.exec", "recursion.next > train.exec",
			"hat.next > bell.exec", "bell.next > shoot.exec", "shoot.next > monte.exec",
			"hat.next > gradient.exec", "gradient.next > broadcast_2.exec",
			"near.enemy > recursion.target", "near.enemy > bell.target", "near.enemy > shoot.target", "near.enemy > gradient.target",
		],
		"upgrades": { &"upgrade_threads": 2, &"weights": 1, &"caching": 1, &"critical_value": 1, &"more_ram": 1, &"pipeline": 1 },
		"tuned": [{
			"blocks": { &"scale": [&"scale", 330, 510], &"k": [&"number", 20, 480, 5], &"many": [&"shoot_k_nearest", 540, 510], &"hash": [&"hash_table", 760, 510] },
			"wires": ["hat.next > scale.exec", "scale.next > many.exec", "k.value > many.k", "many.next > hash.exec", "near.enemy > hash.target"],
			"upgrades": { &"upgrade_threads": 1, &"weights": 2, &"caching": 1, &"more_ram": 1, &"sample_size": 1, &"regularization": 1, &"data_cleaning": 1 },
		}, {
			"blocks": { &"sum": [&"integral", 970, 60], &"taylor": [&"taylor_series", 970, 210], &"limit": [&"limit", 760, 360] },
			"wires": ["train.next > sum.exec", "monte.next > taylor.exec", "near.enemy > taylor.target", "broadcast_2.next > limit.exec"],
			"upgrades": { &"more_ram": 1, &"critical_value": 1 },
		}],
	},
	&"model_clustering": {
		"title": "Clustering",
		"picture": &"cluster_center",
		"topic": &"data",
		"description": "Pulls enemies into a group, then hits the whole group at once.",
		"lesson": "Clustering finds groups of similar things in data, without being told what the groups are.",
		"blocks": {
			&"near": [&"find_nearest_enemy", 20, 170], &"cluster": [&"cluster_center", 20, 290], &"size": [&"number", 20, 410, 4],
			&"group": [&"group_by", 330, 60], &"area": [&"damage_area", 540, 60], &"train": [&"train", 760, 60],
			&"sleep": [&"sleep", 330, 230], &"list": [&"linked_list", 540, 230], &"top": [&"top_three", 760, 230],
			&"filter": [&"filter_nearby", 330, 380], &"monte": [&"monte_carlo", 540, 380], &"shoot": [&"shoot_toward", 760, 380],
		},
		"wires": [
			"hat.next > group.exec", "group.next > area.exec", "area.next > train.exec",
			"hat.next > sleep.exec", "sleep.next > list.exec", "list.next > top.exec",
			"hat.next > filter.exec", "filter.next > monte.exec", "monte.next > shoot.exec",
			"cluster.pos > area.center", "size.value > area.radius",
			"near.enemy > sleep.target", "near.enemy > list.target", "near.enemy > shoot.target",
		],
		"upgrades": { &"upgrade_threads": 2, &"weights": 1, &"caching": 1, &"critical_value": 1, &"more_ram": 1 },
		"tuned": [{
			"blocks": { &"project": [&"projection", 330, 530], &"line": [&"regression_line", 540, 530], &"search": [&"binary_search", 760, 530] },
			"wires": ["hat.next > project.exec", "near.enemy > project.target", "project.next > line.exec", "line.next > search.exec"],
			"upgrades": { &"upgrade_threads": 1, &"weights": 3, &"caching": 2, &"more_ram": 2, &"critical_value": 1, &"regularization": 1, &"data_cleaning": 1 },
		}, {
			"blocks": { &"sum": [&"integral", 970, 60], &"limit": [&"limit", 970, 230], &"taylor": [&"taylor_series", 970, 380] },
			"wires": ["train.next > sum.exec", "top.next > limit.exec", "shoot.next > taylor.exec", "near.enemy > taylor.target"],
			"upgrades": { &"more_ram": 1, &"critical_value": 1 },
		}],
	},
	&"model_expert": {
		"title": "Expert System",
		"picture": &"if",
		"topic": &"coding",
		"description": "Checks how many enemies there are, then picks the right attack.",
		"lesson": "An expert system makes decisions with if-then rules written by people.",
		"blocks": {
			&"near": [&"find_nearest_enemy", 20, 470],
			&"count": [&"enemy_count", 20, 190], &"few": [&"number", 20, 300, 6], &"many": [&"greater_than", 200, 190],
			&"if": [&"if", 380, 60], &"broadcast": [&"broadcast", 600, 20], &"line": [&"regression_line", 800, 20], &"top": [&"top_three", 600, 140],
			&"bot": [&"background_bot", 380, 270], &"mine": [&"breakpoint", 600, 270], &"shield": [&"try_catch", 800, 270],
			&"leak": [&"memory_leak", 380, 400], &"list": [&"linked_list", 600, 400], &"shoot": [&"shoot_toward", 800, 400],
		},
		"wires": [
			"hat.next > if.exec", "count.count > many.a", "few.value > many.b", "many.result > if.cond",
			"if.body > broadcast.exec", "broadcast.next > line.exec", "if.else > top.exec",
			"hat.next > bot.exec", "bot.next > mine.exec", "mine.next > shield.exec",
			"hat.next > leak.exec", "leak.next > list.exec", "list.next > shoot.exec",
			"near.enemy > leak.target", "near.enemy > list.target", "near.enemy > shoot.target",
		],
		"upgrades": { &"upgrade_threads": 2, &"weights": 3, &"caching": 1, &"critical_value": 1, &"more_ram": 2, &"regularization": 1 },
		"tuned": [{
			"blocks": { &"path": [&"shortest_path", 380, 530], &"sorted": [&"sort", 600, 530], &"hash": [&"hash_table", 800, 530] },
			"wires": ["hat.next > path.exec", "path.next > sorted.exec", "sorted.next > hash.exec", "near.enemy > hash.target"],
			"upgrades": { &"upgrade_threads": 1, &"weights": 2, &"caching": 3, &"more_ram": 2, &"critical_value": 2, &"regularization": 2, &"data_cleaning": 1, &"sample_size": 1 },
		}, {
			"blocks": { &"sum": [&"integral", 1000, 270], &"limit": [&"limit", 1000, 400], &"taylor": [&"taylor_series", 1000, 530] },
			"wires": ["shield.next > sum.exec", "shoot.next > limit.exec", "hash.next > taylor.exec", "near.enemy > taylor.target"],
			"upgrades": { &"critical_value": 1, &"sample_size": 1 },
		}],
	},
}

static func start_level(stage: int) -> int:
	return START_LEVELS[mini(stage, START_LEVELS.size() - 1)]

# A model as it's offered at this stage.
static func model_for(id: StringName, stage: int) -> Dictionary:
	var model: Dictionary = MODELS[id].duplicate(true)
	for part in model["tuned"].slice(0, maxi(stage - 1, 0)):
		model["blocks"].merge(part["blocks"])
		model["wires"].append_array(part["wires"])
		for upgrade in part["upgrades"]:
			model["upgrades"][upgrade] = model["upgrades"].get(upgrade, 0) + part["upgrades"][upgrade]
	if stage >= 2:
		for row in model["blocks"].values():  # closer together, so four threads fit on screen
			row[2] = 60 + roundi((row[2] - 60) * 0.8)
	return model

static func heading(stage: int) -> String:
	if stage >= 2:
		return "Choose a fine-tuned model\nTrained on the earlier stages, then adjusted for this one"
	return "Choose a pretrained model\nIt has already learned, so you don't start from zero"

static func cards(stage: int) -> Array:
	return MODELS.keys().map(func(id: StringName) -> Dictionary:
		var model := model_for(id, stage)
		return {
			"id": id, "title": model["title"], "topic": model["topic"],
			"description": model["description"], "lesson": model["lesson"],
			"picture": BlockCatalog.picture_of(model["picture"]),
			"note": "Level %d, with %d blocks and %d upgrades" % [start_level(stage), model["blocks"].size(),
				model["upgrades"].values().reduce(func(sum: int, ranks: int) -> int: return sum + ranks, 0)],
		})

# Give the player everything in a model, and return its program.
static func load_model(id: StringName, stage: int) -> WeaponProgram:
	var model := model_for(id, stage)
	for upgrade in model["upgrades"]:
		for i in model["upgrades"][upgrade]:
			BlockCatalog.apply_grant(upgrade)
	var program := WeaponProgram.new()
	program.add_node(BlockNode.new(&"hat", &"on_fire_tick", {}, Vector2(40, 60)))
	var used := {}
	for block in model["blocks"]:
		var row: Array = model["blocks"][block]
		used[row[0]] = used.get(row[0], 0) + 1
		if used[row[0]] > BlockCatalog.get_owned(row[0]):
			BlockCatalog.apply_grant(row[0])
		program.add_node(BlockNode.new(block, row[0], { "value": row[3] } if row.size() > 3 else {}, Vector2(row[1], row[2])))
	for wire in model["wires"]:
		var ends: PackedStringArray = wire.replace(" > ", ".").split(".")
		program.connect_ports(ends[0], ends[1], ends[2], ends[3])
	return program
