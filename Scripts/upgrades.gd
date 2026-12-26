extends RefCounted

# Character upgrades: level-up cards that work by themselves, with nothing to wire up.
# `step` is what each rank adds. Where it applies is up to the player and weapon scripts,
# which ask BlockCatalog.bonus() for the total. Topics and lessons are in block_lessons.gd.

const ALL := {
	&"caching": { "title": "Caching", "description": "Your weapon reloads 10% faster.", "step": 0.1, "max": 5 },
	&"bandwidth": { "title": "Bandwidth", "description": "You move 10% faster.", "step": 0.1, "max": 5 },
	&"more_ram": { "title": "More RAM", "description": "+25 max health, and heals you by 25.", "step": 25.0, "max": 5 },
	&"data_cleaning": { "title": "Data Cleaning", "description": "You recover 1% more of your health every second.", "step": 1.0, "max": 5 },
	&"pipeline": { "title": "Pipeline", "description": "Every shot passes through 1 more enemy.", "step": 1.0, "max": 3 },
	&"sample_size": { "title": "Sample Size", "description": "Shoot Toward and Shoot K Nearest fire 1 more shot at each target.", "step": 1.0, "max": 3 },
	&"critical_value": { "title": "Critical Value", "description": "+10% chance for an attack to do double damage.", "step": 0.1, "max": 5 },
	&"learning_rate": { "title": "Learning Rate", "description": "You gain 25% more XP.", "step": 0.25, "max": 4 },
	&"weights": { "title": "Weights", "description": "All your attacks do 20% more damage.", "step": 0.2, "max": 5 },
	&"regularization": { "title": "Regularization", "description": "Enemies do 10% less damage to you.", "step": 0.1, "max": 5 },
}
