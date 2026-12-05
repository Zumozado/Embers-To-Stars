// The land, drawn as one surface under everything else. Each pixel blends the ground
// textures of the three nearest hexes (the triangle between their centres), so terrain
// types flow into each other along wavy, uneven edges instead of meeting at hex lines.
// Weights are roughened with noise and tilted by each texture's own light and dark
// (grass tufts poke into the sand), then sharpened so most of a hex keeps its own ground.
// Visibility is blended the same way, so remembered land fades in softly.
shader_type canvas_item;
#include "res://shaders/noise.gdshaderinc"

uniform sampler2DArray ground_tex : filter_linear_mipmap, repeat_enable;  // one layer per land terrain
uniform sampler2D cell_tex : filter_nearest;  // r = layer / 255, g = 1 for explored land
uniform sampler2D vis_tex : filter_nearest;   // r = brightness (1 visible, 0.5 remembered)
uniform vec2 origin;
uniform vec2 tex_size;
uniform float hex_size = 40.0;
uniform float tex_px = 240.0;
uniform float edge_noise = 0.42;   // how far the borders wander
uniform float sharpness = 5.0;     // higher = narrower transitions
uniform float patch_strength = 0.09;
uniform float grain_strength = 0.035;

varying vec2 world;

void vertex() {
	world = VERTEX;
}

vec4 cell(vec2 qr) {
	vec2 c = qr - origin;
	if (c.x < 0.0 || c.y < 0.0 || c.x >= tex_size.x || c.y >= tex_size.y) {
		return vec4(0.0);
	}
	return texelFetch(cell_tex, ivec2(c), 0);
}

float vis(vec2 qr) {
	vec2 c = clamp(qr - origin, vec2(0.0), tex_size - 1.0);
	return texelFetch(vis_tex, ivec2(c), 0).r;
}

void fragment() {
	float q = (sqrt(3.0) / 3.0 * world.x - world.y / 3.0) / hex_size;
	float r = (2.0 / 3.0 * world.y) / hex_size;
	vec2 b = floor(vec2(q, r));
	vec2 f = vec2(q, r) - b;
	vec2 A; vec2 B; vec2 C; vec3 w;
	if (f.x + f.y < 1.0) {
		A = b; B = b + vec2(1.0, 0.0); C = b + vec2(0.0, 1.0);
		w = vec3(1.0 - f.x - f.y, f.x, f.y);
	} else {
		A = b + vec2(1.0, 1.0); B = b + vec2(1.0, 0.0); C = b + vec2(0.0, 1.0);
		w = vec3(f.x + f.y - 1.0, 1.0 - f.y, 1.0 - f.x);
	}
	vec4 ca = cell(A);
	vec4 cb = cell(B);
	vec4 cc = cell(C);
	vec3 land = vec3(step(0.5, ca.g), step(0.5, cb.g), step(0.5, cc.g));
	if (land.x + land.y + land.z < 0.5) {
		discard;
	}
	vec2 uv = world / tex_px;
	vec3 ta = texture(ground_tex, vec3(uv, round(ca.r * 255.0))).rgb;
	vec3 tb = texture(ground_tex, vec3(uv, round(cb.r * 255.0))).rgb;
	vec3 tc = texture(ground_tex, vec3(uv, round(cc.r * 255.0))).rgb;
	// wandering borders: each hex gets its own noise field
	vec3 n = vec3(fbm(world / 46.0 + A * 3.17), fbm(world / 46.0 + B * 3.17), fbm(world / 46.0 + C * 3.17)) - 0.5;
	vec3 lum = vec3(dot(ta, vec3(0.333)), dot(tb, vec3(0.333)), dot(tc, vec3(0.333)));
	vec3 wb = max(w + n * edge_noise + (lum - 0.4) * 0.25, vec3(0.0)) * land;
	wb = pow(wb, vec3(sharpness));
	float sum = wb.x + wb.y + wb.z;
	if (sum < 1e-5) {
		wb = land;  // all weights fell to zero: share between the land hexes
		sum = wb.x + wb.y + wb.z;
	}
	wb /= sum;
	vec3 col = ta * wb.x + tb * wb.y + tc * wb.z;
	// soft visibility: brightness blended over the smooth weights of the land hexes
	vec3 ws = (w * w * (3.0 - 2.0 * w)) * land;
	ws /= max(ws.x + ws.y + ws.z, 1e-5);
	float bright = vis(A) * ws.x + vis(B) * ws.y + vis(C) * ws.z;
	// the same painted unevenness as the rest of the map
	float p = fbm(world / 110.0);
	float g = hash21(floor(world / 1.6)) - 0.5;
	col *= 1.0 + (p - 0.5) * 2.0 * patch_strength + g * grain_strength;
	COLOR = vec4(col * bright, 1.0);
}
