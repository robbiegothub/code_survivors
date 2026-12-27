extends RefCounted

# What each block teaches: its topic, and one plain sentence linking it to the real idea.
# Shown on level-up cards and as a tooltip in the block editor. Keep these short and true.

const TOPICS := {
	&"coding": { "label": "Coding", "color": Color(0.45, 0.75, 1.0) },
	&"algorithms": { "label": "Algorithms", "color": Color(1.0, 0.6, 0.35) },
	&"linear_algebra": { "label": "Linear Algebra", "color": Color(0.89, 0.82, 0.63) },
	&"calculus": { "label": "Calculus", "color": Color(0.75, 0.9, 0.42) },
	&"data": { "label": "Data Science", "color": Color(0.45, 0.9, 0.6) },
	&"statistics": { "label": "Statistics", "color": Color(1.0, 0.8, 0.35) },
	&"ml": { "label": "Machine Learning", "color": Color(0.85, 0.6, 1.0) },
}

const LESSONS := {
	# Coding
	&"on_fire_tick": [&"coding", "Programs often wait for an event, then run. This event is a timer."],
	&"on_kill": [&"coding", "An event handler: code that waits for something to happen."],
	&"on_take_damage": [&"coding", "Apps react to events too: a tap, a message, a lost connection."],
	&"shoot_toward": [&"coding", "A function call: pass in a target and it does a job."],
	&"heal_self": [&"coding", "The number you pass in is a parameter. It changes what the function does."],
	&"boost_damage": [&"coding", "Order matters: a boost only affects code that runs after it."],
	&"pierce": [&"coding", "Order matters: this changes the shots that come after it."],
	&"damage_area": [&"coding", "A function can take several inputs. This one needs a place and a size."],
	&"number": [&"coding", "A constant: a value that doesn't change while the program runs."],
	&"variable": [&"coding", "A variable remembers a value so you can use it later."],
	&"set_variable": [&"coding", "Assignment: x = 5 replaces whatever was in x."],
	&"change_variable": [&"coding", "x = x + 1 is how programs count things."],
	&"add": [&"coding", "An operator takes inputs and gives back one result."],
	&"multiply": [&"coding", "Multiplying grows fast. That's why loops inside loops get slow."],
	&"greater_than": [&"coding", "Comparisons turn numbers into true or false, so code can decide."],
	&"less_than": [&"coding", "Comparisons turn numbers into true or false, so code can decide."],
	&"and": [&"coding", "Boolean logic: AND makes a search filter stricter."],
	&"or": [&"coding", "Boolean logic: OR makes a search filter looser."],
	&"not": [&"coding", "Boolean logic: NOT flips true and false."],
	&"repeat": [&"coding", "A for-loop: say how many times, and the computer does the repeating."],
	&"while": [&"coding", "If a while-loop's condition never turns false, it's an infinite loop."],
	&"if": [&"coding", "Branching: code picks a path based on a condition."],
	&"break": [&"coding", "Leave a loop early, like stopping a search once you find the answer."],
	&"return": [&"coding", "Leave a function early and skip the rest of it."],
	&"broadcast": [&"coding", "Broadcasting sends the same message to everyone at once."],
	&"linked_list": [&"coding", "Each item in a linked list points to the next one."],
	&"recursion": [&"coding", "A recursive function calls itself on smaller pieces until it reaches a stopping point."],
	&"background_bot": [&"coding", "A background process keeps working while the main program does other things."],
	&"breakpoint": [&"coding", "A breakpoint stops a program at a chosen line so you can look for bugs."],
	&"memory_leak": [&"coding", "A memory leak slowly uses up memory until the program crashes."],
	&"sleep": [&"coding", "sleep() tells a program to pause before carrying on."],
	&"try_catch": [&"coding", "Try/catch handles an error so one mistake doesn't crash the program."],
	&"overclock": [&"coding", "Overclocking runs a chip faster than its normal speed."],
	&"upgrade_complexity": [&"coding", "Big-O describes how work grows with data. A loop inside a loop is O(n²)."],
	&"upgrade_threads": [&"coding", "Multithreading: split up work so the parts run at the same time."],
	&"caching": [&"coding", "A cache keeps recent results close by, so you don't have to work them out again."],
	&"bandwidth": [&"coding", "Bandwidth is how much data can move in a second."],
	&"more_ram": [&"coding", "RAM is a computer's short-term memory. More of it lets you do more at once."],
	# Algorithms
	&"sort": [&"algorithms", "Sorting puts things in order, which makes many other jobs faster."],
	&"binary_search": [&"algorithms", "Binary search halves what's left to check at every step, so even huge lists are quick."],
	&"hash_table": [&"algorithms", "A hash table finds things straight away, without looking through the rest."],
	&"shortest_path": [&"algorithms", "Map apps use shortest-path algorithms to find the quickest route."],
	# Linear algebra
	&"projection": [&"linear_algebra", "A projection is a vector's shadow on a line."],
	&"transform": [&"linear_algebra", "One matrix can move every point at once. That's how games turn 3D worlds."],
	&"scale": [&"linear_algebra", "Doubling a vector makes it twice as long. It still points the same way."],
	&"dot_product": [&"linear_algebra", "The dot product measures how much two vectors point the same way."],
	# Calculus
	&"integral": [&"calculus", "An integral adds up many tiny amounts to find the total."],
	&"taylor_series": [&"calculus", "A Taylor series adds simple terms, and each one brings it closer to the real curve."],
	&"limit": [&"calculus", "A limit is the value you get closer and closer to, even if you never reach it."],
	&"rate_of_change": [&"calculus", "A derivative says how fast something is changing right now, like a car's speed."],
	# Data science
	&"data_cleaning": [&"data", "Fixing gaps and mistakes in data is often the biggest part of the job."],
	&"pipeline": [&"data", "A pipeline passes data from one step straight to the next."],
	&"find_nearest_enemy": [&"data", "A linear search: check every item and keep the closest."],
	&"weakest_enemy": [&"data", "Finding the minimum: the smallest value in your data."],
	&"strongest_enemy": [&"data", "Finding the maximum: the largest value in your data."],
	&"enemy_count": [&"data", "Counting is often the first thing to do with new data."],
	&"player_health_percent": [&"data", "Percentages put different-sized things on the same scale."],
	&"closest_enemy_distance": [&"data", "A feature: one useful number measured from a messy world."],
	&"player_position": [&"data", "Two numbers, x and y, are enough to mark a point on a map."],
	&"enemy_position": [&"data", "Reading one field of a record, like one column in a table."],
	&"filter_nearby": [&"data", "Filtering removes the rows you don't want from your data."],
	&"group_by": [&"data", "Grouping gathers rows that belong together so you can study them as one."],
	&"top_three": [&"data", "Sort your data, then keep the top few. It's a very common question to ask."],
	# Statistics
	&"sample_size": [&"statistics", "The bigger your sample, the more you can trust the result."],
	&"critical_value": [&"statistics", "A result past the critical value is unlikely to be just luck."],
	&"random_enemy": [&"statistics", "Random sampling: every item has the same chance of being picked."],
	&"coin_flip": [&"statistics", "A 50% chance. The coin doesn't remember earlier flips."],
	&"one_in_n": [&"statistics", "1 in 5 means about 20% over many tries, not every fifth try."],
	&"average_distance": [&"statistics", "The mean: add everything up, then divide by how many there are."],
	&"average_position": [&"statistics", "The mean works on places too: it's the middle of the crowd."],
	&"outlier_enemy": [&"statistics", "An outlier sits far from the rest of the data."],
	&"monte_carlo": [&"statistics", "Monte Carlo methods use lots of random tries to estimate an answer."],
	&"bell_curve": [&"statistics", "In a bell curve, most values are near the middle and few are far away."],
	# Machine learning
	&"learning_rate": [&"ml", "The learning rate sets how big a step a model takes each time it learns."],
	&"weights": [&"ml", "Weights set how much each input counts. Training is the search for good ones."],
	&"regularization": [&"ml", "Regularization stops a model from reacting too strongly to noise."],
	&"cluster_center": [&"ml", "Clustering finds groups in data without being told what they are."],
	&"shoot_k_nearest": [&"ml", "k-nearest neighbours makes predictions from the k most similar examples."],
	&"train": [&"ml", "A learning curve: big gains at first, then smaller and smaller ones."],
	&"gradient_shot": [&"ml", "Gradient descent improves a model with many small steps in the right direction."],
	&"prune": [&"ml", "Pruning removes the parts of a model that matter least."],
	&"regression_line": [&"ml", "Linear regression finds the straight line that best fits the points."],
	&"perceptron": [&"ml", "A simple artificial neuron. Neural networks connect many of them."],
}

static func topic_of(type: StringName) -> StringName:
	return LESSONS[type][0]

static func lesson_of(type: StringName) -> String:
	return LESSONS[type][1]
