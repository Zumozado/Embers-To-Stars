// Gives the flat-coloured terrain a painted, uneven look: large soft patches plus fine grain.
shader_type canvas_item;
#include "res://shaders/noise.gdshaderinc"

uniform float patch_strength = 0.09;
uniform float grain_strength = 0.035;
varying vec2 world;

void vertex() {
	world = VERTEX;
}

void fragment() {
	vec4 c = COLOR;
	float n = fbm(world / 110.0);
	float g = hash21(floor(world / 1.6)) - 0.5;
	c.rgb *= 1.0 + (n - 0.5) * 2.0 * patch_strength + g * grain_strength;
	COLOR = c;
}
