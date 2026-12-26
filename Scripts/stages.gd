extends RefCounted

# Every stage, in the order they're played. The boss arrives when the goal is met:
#   time: seconds survived    kills: enemies defeated    levels: levels gained
# Goals count from the start of the stage, so they work for runs carried into it too.

const ALL := [
	{
		"title": "Coding",
		"goal": "time",
		"amount": 600,
		"boss": {
			"name": "Infinite Loop",
			"hint": "It never stops by itself.",
			"health": 1000,
			"lesson": "Every loop needs a way to stop. Without one, it runs forever.",
		},
	},
]
