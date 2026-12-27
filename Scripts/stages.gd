extends RefCounted

# Every stage, in the order they're played. The boss arrives when the goal is met:
#   time: seconds survived    kills: enemies defeated    levels: levels gained
#   puzzle: rounds of the vector puzzle solved; `puzzle` lists them, see vector_puzzle.gd
# Goals count from the start of the stage, so they work for runs carried into it too.
#
# pacing: [start, end] over the first ten minutes, for how many enemies arrive per second
# and how much health and speed they have compared with stage 1's first enemy. Each stage
# picks up about where the last one ended. A `curve` sends them in waves of so many seconds,
# with `swing` for how far the rate goes up and down; the player sees it as a graph.
#
# notes: messages from the stage itself, `from` so many seconds in. {sent} is how many
# enemies have come so far.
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
	{
		"title": "Linear Algebra",
		"about": "Vectors, matrices and transformations",
		"goal": "puzzle",
		"amount": 3,
		# `from` is the earliest second a round opens, so solving fast can't bring the boss
		# before the player has had time to grow.
		"puzzle": [
			{ "from": 15, "a": Vector2i(1, 0), "b": Vector2i(0, 1), "target": Vector2i(3, 2),
				"title": "Reach the target", "hint": "Follow the marker, then run over the pads to add steps of a and b.",
				"lesson": "Adding up steps of arrows is called a linear combination." },
			{ "from": 150, "a": Vector2i(2, 1), "b": Vector2i(-1, 1), "target": Vector2i(3, 3),
				"title": "A second puzzle", "hint": "The arrows are slanted now. Combine them to reach the target.",
				"lesson": "Slanted arrows still reach everywhere, as long as they aren't on one line." },
			{ "from": 285, "a": Vector2i(1, 1), "b": Vector2i(2, 2), "swap": Vector2i(-1, 1), "target": Vector2i(-1, 3),
				"title": "The last puzzle", "hint": "Look closely at which way a and b point.",
				"lesson": "Two arrows on one line can't fill a plane. That's what singular means." },
		],
		"pacing": { "spawns": [3.5, 10.0], "health": [4.5, 14.0], "speed": [1.35, 1.7] },
		"enemies": [
			{ "name": "Scalar", "scene": "res://Scenes/scalar.tscn", "from": 40, "share": 0.05, "cost": 3,
				"hint": "Multiplies by 2: enemies near it get twice as tough. Stop it first!" },
			{ "name": "Eigenvector", "scene": "res://Scenes/eigenvector.tscn", "from": 80, "share": 0.08, "cost": 2,
				"hint": "It never changes direction, it only gets faster. Step aside!" },
			{ "name": "Rotation Matrix", "scene": "res://Scenes/rotation_matrix.tscn", "from": 165, "share": 0.05, "cost": 5,
				"hint": "One rotation turns all four corners at once." },
		],
		"boss": {
			"name": "Singular Matrix",
			"scene": "res://Scenes/singular_matrix.tscn",
			"hint": "When its two arrows line up, nothing gets through. Keep circling!",
			"health": 18000,
			"lesson": "A singular matrix squashes a whole plane onto a line. Its determinant is 0, and it can't be undone.",
			"picture": "res://Assets/art/singular_matrix.svg",
			"broken": "res://Assets/art/singular_matrix_broken.svg",
		},
	},
	{
		"title": "Calculus",
		"about": "Rates of change, and adding them up",
		"goal": "time",
		"amount": 300,
		"pacing": { "spawns": [4.5, 10.5], "health": [9.0, 21.0], "speed": [1.45, 1.75], "curve": { "seconds": 50.0, "swing": 0.7 } },
		"notes": [
			{ "from": 3, "title": "Enemies follow the curve", "hint": "The arrow is its slope. Uphill means more are coming." },
			{ "from": 50, "title": "Top or bottom?", "hint": "The curve turns where its slope is 0. That's how calculus finds highs and lows." },
			{ "from": 150, "title": "{sent} enemies so far", "hint": "Add up the whole area under the curve and you get them all. That's an integral." },
		],
		"enemies": [
			{ "name": "Riemann Sum", "scene": "res://Scenes/riemann_sum.tscn", "from": 20, "share": 0.08, "cost": 2,
				"hint": "It adds up every second it's alive. Don't leave it for later!" },
			{ "name": "Derivative", "scene": "res://Scenes/derivative.tscn", "from": 75, "share": 0.1, "cost": 2,
				"hint": "It sees how fast you're moving and cuts you off. Change direction!" },
			{ "name": "Asymptote", "scene": "res://Scenes/asymptote.tscn", "from": 115, "share": 0.05, "cost": 3,
				"hint": "It gets closer and closer, but never touches you. It shoots instead." },
		],
		"boss": {
			"name": "Divergence",
			"scene": "res://Scenes/divergence.tscn",
			"hint": "Catch the glowing terms! Every one you miss comes back as two.",
			"health": 30000,
			"lesson": "Add up numbers that keep growing and the sum never settles: it diverges. If they shrink fast enough, it converges.",
			"picture": "res://Assets/art/divergence.svg",
			"broken": "res://Assets/art/divergence_broken.svg",
		},
	},
	# Not built yet: shown on the stage selection screen only.
	{ "title": "Probability & Statistics", "about": "Chance, spread and what data can tell you" },
	{ "title": "Data Science", "about": "Cleaning, joining and exploring data" },
	{ "title": "Machine Learning", "about": "Programs that learn from examples" },
	{ "title": "Deep Learning", "about": "Neural networks, layer by layer" },
]

static func is_built(stage: int) -> bool:
	return stage < ALL.size() and ALL[stage].has("goal")
