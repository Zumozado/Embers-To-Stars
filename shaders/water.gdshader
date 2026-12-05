// Water hexes. With a water texture (see water_tex.gdshaderinc) this draws the moving
// water itself, opaque, so overlapping hexes leave no seams; COLOR.rgb is the brightness
// (darker for remembered water). Without one it only adds soft moving highlights over
// the flat colour, with COLOR.a as strength.
shader_type canvas_item;
#include "res://shaders/noise.gdshaderinc"
#include "res://shaders/water_tex.gdshaderinc"

varying vec2 world;

void vertex() {
	world = VERTEX;
}

void fragment() {
	vec2 p = world / 38.0;
	float t = TIME * 0.5;
	float w = sin(p.x * 1.9 + t * 1.3 + vnoise(p * 0.7 + t * 0.1) * 4.0)
		* sin(p.y * 2.5 - t + vnoise(p * 1.3 - t * 0.15) * 3.0);
	vec3 light = vec3(0.85, 0.95, 1.0);
	if (has_water_tex) {
		vec3 col = water_colour(world, TIME);
		col = mix(col, light, smoothstep(0.5, 0.95, w) * 0.1);
		COLOR = vec4(col * COLOR.rgb, 1.0);
	} else {
		float a = smoothstep(0.5, 0.95, w) * 0.28;
		COLOR = vec4(light, a * COLOR.a);
	}
}
