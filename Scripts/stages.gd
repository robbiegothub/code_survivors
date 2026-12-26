extends RefCounted

# Every stage, in the order they're played. The boss arrives when the goal is met:
#   time: seconds survived    kills: enemies defeated    levels: levels gained
# Goals count from the start of the stage, so they work for runs carried into it too.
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
		},
	},
	# Not built yet: shown on the stage selection screen only.
	{ "title": "Algorithms", "about": "Sorting, searching and doing less work" },
	{ "title": "Linear Algebra", "about": "Vectors, matrices and transformations" },
	{ "title": "Calculus", "about": "Rates of change, and adding them up" },
	{ "title": "Probability & Statistics", "about": "Chance, spread and what data can tell you" },
	{ "title": "Data Science", "about": "Cleaning, joining and exploring data" },
	{ "title": "Machine Learning", "about": "Programs that learn from examples" },
	{ "title": "Deep Learning", "about": "Neural networks, layer by layer" },
]

static func is_built(stage: int) -> bool:
	return stage < ALL.size() and ALL[stage].has("goal")
