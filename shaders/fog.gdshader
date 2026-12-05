// Unexplored land as slowly drifting cloud with soft, ragged edges.
shader_type canvas_item;
#include "res://shaders/noise.gdshaderinc"

uniform vec3 dark = vec3(0.07, 0.065, 0.06);
uniform vec3 light = vec3(0.2, 0.185, 0.165);
varying vec2 world;

void vertex() {
	world = VERTEX;
}

void fragment() {
	float mask = COLOR.a;
	vec2 drift = vec2(TIME * 0.012, TIME * 0.006);
	float n = fbm(world / 170.0 + drift);
	float n2 = fbm(world / 60.0 - drift * 2.0);
	vec3 col = mix(dark, light, smoothstep(0.3, 0.8, n * 0.7 + n2 * 0.3));
	float a = clamp(mask * 1.7 - n2 * 0.7, 0.0, 1.0);
	COLOR = vec4(col, a);
}
