// Shared by water.gdshader and coast.gdshader: the water texture (art/terrain/water.png)
// with a second, slowly drifting copy mixed in so the waves seem to move. Both shaders
// give the same colour at the same place, so water hexes and the water inside coast
// hexes meet without a seam.
uniform sampler2D water_tex : repeat_enable, filter_linear_mipmap;
uniform bool has_water_tex = false;
uniform float tex_px = 560.0;

vec3 water_colour(vec2 world_pos, float time) {
	vec2 uv = world_pos / tex_px;
	vec3 still = texture(water_tex, uv).rgb;
	vec3 l1 = texture(water_tex, uv * 0.87 + vec2(0.31, 0.17) + vec2(0.011, 0.004) * time).rgb;
	vec3 l2 = texture(water_tex, uv * 1.13 + vec2(0.62, 0.45) + vec2(-0.006, 0.009) * time).rgb;
	vec3 col = mix(still, (l1 + l2) * 0.5, 0.5);
	// lighter crests where the drifting layers cross
	float crest = smoothstep(0.30, 0.48, max(l1.g, l2.g));
	return mix(col, vec3(0.62, 0.86, 0.9), crest * 0.22);
}
