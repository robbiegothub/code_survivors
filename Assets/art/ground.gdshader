shader_type canvas_item;

// Mixes in the lit board around the player.
uniform sampler2D lit : repeat_enable, filter_linear_mipmap;
uniform vec2 light = vec2(0.0);
uniform float radius = 330.0;
varying vec2 pos;

void vertex() {
	pos = VERTEX;
}

void fragment() {
	float near = clamp(1.0 - distance(pos, light) / radius, 0.0, 1.0);
	COLOR = mix(texture(TEXTURE, UV), texture(lit, UV), pow(near, 1.5) * 0.9);
}
