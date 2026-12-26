extends TextureRect

# The circuit board behind the menus, lit in the middle. Put it first in a screen.

const Look := preload("res://Scripts/look.gd")
const GLITCHES := [preload("res://Assets/art/glitch_0.svg"), preload("res://Assets/art/glitch_1.svg"), preload("res://Assets/art/glitch_2.svg")]

# Threats waiting in the dark, as shares of the screen from its centre.
const LURKING: Array[Vector2] = [Vector2(-0.88, 0.62), Vector2(-0.74, 0.86), Vector2(0.9, -0.5), Vector2(0.84, 0.74)]

var threats := true
var light_radius := 620.0
var light_offset := Vector2.ZERO

var _time := 0.0

func _init() -> void:
	texture = preload("res://Assets/art/ground.svg")
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_TILE
	texture_repeat = TEXTURE_REPEAT_ENABLED
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	material = ShaderMaterial.new()
	material.shader = preload("res://Assets/art/ground.gdshader")
	material.set_shader_parameter("lit", preload("res://Assets/art/ground_lit.svg"))

func _ready() -> void:
	if threats:
		for i in LURKING.size():
			var glitch := Sprite2D.new()
			glitch.scale = Vector2.ONE * Look.ART_SCALE * 1.25
			glitch.modulate = Color(0.62, 0.62, 0.7)
			add_child(glitch)

func _process(delta: float) -> void:
	_time += delta
	material.set_shader_parameter("light", size / 2.0 + light_offset)
	material.set_shader_parameter("radius", light_radius)
	for i in get_child_count():
		var glitch: Sprite2D = get_child(i)
		glitch.position = size / 2.0 + size / 2.0 * LURKING[i]
		if not Settings.reduce_motion:
			glitch.position += Vector2(sin(_time * 0.7 + i * 2.0) * 8.0, sin(_time * 2.0 + i) * 3.0)
		var beat := fposmod(_time * 0.6 + i * 0.37, 1.0)
		glitch.texture = GLITCHES[1 + i % 2] if beat < 0.06 and not Settings.reduce_flashing else GLITCHES[0]
