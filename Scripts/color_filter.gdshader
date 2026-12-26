shader_type canvas_item;
render_mode unshaded, blend_disabled;

// Color blindness correction over the whole screen: works out what the player can't see,
// then moves that difference into colors they can. White, black and greys don't change.
// Made for a viewport without HDR 2D, where the screen texture is sRGB.

// 1 = protanopia (red), 2 = deuteranopia (green), 3 = tritanopia (blue). Hide the node for
// "off", so no copy of the screen is made.
uniform int mode : hint_range(0, 3) = 0;
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;

// The matrices are written row by row, so use them as `color * MATRIX`.
// How each type sees LINEAR RGB. From libDaltonLens (public domain).
const mat3 SEEN_PROTAN = mat3( // Vienot 1999
	vec3(0.11238, 0.88762, 0.0),
	vec3(0.11238, 0.88762, 0.0),
	vec3(0.00401, -0.00401, 1.0));
const mat3 SEEN_DEUTAN = mat3( // Vienot 1999
	vec3(0.29275, 0.70725, 0.0),
	vec3(0.29275, 0.70725, 0.0),
	vec3(-0.02234, 0.02234, 1.0));
const mat3 SEEN_TRITAN_A = mat3( // Brettel 1997, one side of the plane
	vec3(1.01277, 0.13548, -0.14826),
	vec3(-0.01243, 0.86812, 0.14431),
	vec3(0.07589, 0.80500, 0.11911));
const mat3 SEEN_TRITAN_B = mat3( // Brettel 1997, the other side
	vec3(0.93678, 0.18979, -0.12657),
	vec3(0.06154, 0.81526, 0.12320),
	vec3(-0.37562, 1.12767, 0.24796));
const vec3 TRITAN_PLANE = vec3(0.03901, -0.02788, -0.01113);

// Where the lost difference goes, in sRGB. Chosen by measuring how far apart the colors in
// Scripts/look.gd, block_lessons.gd and block_catalog.gd end up for each type, while keeping
// enemies easy to see against the board. Measure again if those colors change.
const mat3 SHIFT_PROTAN = mat3(
	vec3(0.46, -0.05, 0.0),
	vec3(-0.2, 0.02, 0.0),
	vec3(-0.15, -0.33, 0.0));
const mat3 SHIFT_DEUTAN = mat3(
	vec3(1.18, 1.2, 0.0),
	vec3(0.5, 0.22, 0.0),
	vec3(-0.31, -0.65, 0.0));
const mat3 SHIFT_TRITAN = mat3(
	vec3(-0.2, 0.0, -0.15),
	vec3(-1.2, 1.0, 0.0),
	vec3(-0.5, 0.0, 0.0));

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThanEqual(c, vec3(0.04045)));
}

vec3 to_srgb(vec3 c) {
	c = clamp(c, 0.0, 1.0);
	return mix(1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, c * 12.92, lessThanEqual(c, vec3(0.0031308)));
}

void fragment() {
	vec3 color = textureLod(screen_texture, SCREEN_UV, 0.0).rgb;
	vec3 linear = to_linear(color);
	vec3 seen = linear;
	mat3 shift = mat3(0.0);
	if (mode == 1) {
		seen = linear * SEEN_PROTAN;
		shift = SHIFT_PROTAN;
	} else if (mode == 2) {
		seen = linear * SEEN_DEUTAN;
		shift = SHIFT_DEUTAN;
	} else if (mode == 3) {
		seen = dot(linear, TRITAN_PLANE) >= 0.0 ? linear * SEEN_TRITAN_A : linear * SEEN_TRITAN_B;
		shift = SHIFT_TRITAN;
	}
	vec3 lost = color - to_srgb(seen);
	COLOR = vec4(clamp(color + strength * (lost * shift), 0.0, 1.0), 1.0);
}
