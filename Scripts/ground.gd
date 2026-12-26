extends Sprite2D

# The circuit board. It follows the player in whole tiles, so it never runs out, and its
# copper lights up around them.

const TILE := 1536.0
const START := Vector2(-688, 204)  # an open spot with traces all around

@onready var _player: Node2D = get_tree().get_first_node_in_group("player")

func _process(_delta: float) -> void:
	position = START + (_player.global_position - START).snappedf(TILE)
	material.set_shader_parameter("light", _player.global_position - position)
