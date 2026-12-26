extends RefCounted

# Every stage, in the order they're played. The boss arrives when the goal is met:
#   time: seconds survived    kills: enemies defeated    levels: levels gained
# Goals count from the start of the stage, so they work for runs carried into it too.
#
# pacing: [start, end] over the first ten minutes, for how many enemies arrive per second
# and how much health and speed they have compared with stage 1's first enemy. Each stage
# picks up about where the last one ended.
#
# enemies: what joins the basic enemy. `from` is seconds into the stage, `share` is how
# often it's picked, `cost` is how many basic enemies it takes the place of, and `pair`
# sends two from opposite sides. The hint is shown the first time one appears.

const ALL := [
	{
		"title": "Coding",
		"about": "Loops, conditions and events",
		"goal": "time",
		"amount": 600,
		"pacing": { "spawns": [0.4, 3.5], "health": [1.0, 2.0], "speed": [1.0, 1.35] },
		"enemies": [
			{ "name": "Fork Bomb", "scene": "res://Scenes/fork_bomb.tscn", "from": 90, "share": 0.12, "cost": 4,
				"hint": "A program that keeps making copies of itself." },
			{ "name": "Race Condition", "scene": "res://Scenes/race_condition.tscn", "from": 210, "share": 0.08, "cost": 4, "pair": true,
				"hint": "Two tasks rush for the same thing. Who gets there first?" },
			{ "name": "Firewall", "scene": "res://Scenes/firewall.tscn", "from": 330, "share": 0.08, "cost": 3,
				"hint": "It blocks traffic from the front. Go around!" },
		],
		"boss": {
			"name": "Infinite Loop",
			"scene": "res://Scenes/infinite_loop.tscn",
			"hint": "It never stops by itself. Look for the exit.",
			"health": 1000,
			"lesson": "Every loop needs a way to stop. Without one, it runs forever.",
			"picture": "res://Assets/art/boss_head.svg",
			"broken": "res://Assets/art/infinite_loop_broken.svg",
		},
	},
	{
		"title": "Algorithms",
		"about": "Sorting, searching and doing less work",
		"goal": "kills",
		"amount": 1000,
		"pacing": { "spawns": [2.5, 9.0], "health": [2.4, 6.5], "speed": [1.2, 1.7] },
		"enemies": [
			{ "name": "Bubble", "scene": "res://Scenes/bubble.tscn", "from": 15, "share": 0.15, "cost": 1,
				"hint": "Bubble sort: it swaps places until it reaches the front." },
			{ "name": "Binary Searcher", "scene": "res://Scenes/binary_searcher.tscn", "from": 90, "share": 0.1, "cost": 2,
				"hint": "Each jump halves the distance to you. Watch where it lands." },
			{ "name": "Brute Force", "scene": "res://Scenes/brute_force.tscn", "from": 180, "share": 0.05, "cost": 5,
				"hint": "It just tries everything. Slow, but it always gets there." },
		],
		"boss": {
			"name": "Worst Case",
			"scene": "res://Scenes/worst_case.tscn",
			"hint": "The bigger its input, the harder it gets. Keep n small!",
			"health": 3800,
			"lesson": "The worst case is the slowest an algorithm can get. It matters most when the input is big.",
			"picture": "res://Assets/art/worst_case.svg",
			"broken": "res://Assets/art/worst_case_broken.svg",
		},
	},
	# Not built yet: shown on the stage selection screen only.
	{ "title": "Linear Algebra", "about": "Vectors, matrices and transformations" },
	{ "title": "Calculus", "about": "Rates of change, and adding them up" },
	{ "title": "Probability & Statistics", "about": "Chance, spread and what data can tell you" },
	{ "title": "Data Science", "about": "Cleaning, joining and exploring data" },
	{ "title": "Machine Learning", "about": "Programs that learn from examples" },
	{ "title": "Deep Learning", "about": "Neural networks, layer by layer" },
]

static func is_built(stage: int) -> bool:
	return stage < ALL.size() and ALL[stage].has("goal")
