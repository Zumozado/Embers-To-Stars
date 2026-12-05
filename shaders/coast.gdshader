// Organic coastlines. Land/water is interpolated between hex centres (the triangle
// between three neighbouring hexes) and pushed around by noise, so the shore curves
// freely instead of following hex edges. Draws beaches and shallows on both sides.
shader_type canvas_item;
#include "res://shaders/noise.gdshaderinc"
#include "res://shaders/water_tex.gdshaderinc"

uniform sampler2D land_tex : filter_nearest;   // rgb = terrain colour, a = 1 for land
uniform sampler2D vis_tex : filter_nearest;    // r = brightness (1 visible, 0.5 remembered)
uniform vec2 origin;                            // axial (q, r) of texel (0, 0)
uniform vec2 tex_size;
uniform float hex_size = 40.0;
uniform vec3 sand = vec3(0.86, 0.79, 0.56);
uniform vec3 shallow = vec3(0.24, 0.56, 0.6);
uniform vec3 deep_col = vec3(0.01, 0.06, 0.13);
uniform float deep_alpha = 0.68;
uniform float coast_alpha = 0.22;
uniform vec4 mouths[32];          // river mouths: xy = where the river meets the shore, zw = direction out to sea × river half-width
uniform int mouth_count = 0;

varying vec2 world;

void vertex() {
	world = VERTEX;
}

vec4 hexdata(vec2 qr) {
	vec2 c = qr - origin;
	if (c.x < 0.0 || c.y < 0.0 || c.x >= tex_size.x || c.y >= tex_size.y) {
		return vec4(0.0);
	}
	return texelFetch(land_tex, ivec2(c), 0);
}

vec2 axial_round(vec2 f) {
	vec3 cube = vec3(f.x, -f.x - f.y, f.y);
	vec3 r = round(cube);
	vec3 d = abs(r - cube);
	if (d.x > d.y && d.x > d.z) {
		r.x = -r.y - r.z;
	} else if (d.y > d.z) {
		r.y = -r.x - r.z;
	} else {
		r.z = -r.x - r.y;
	}
	return vec2(r.x, r.z);
}

// How much the beach is cut away where a river meets the sea (0..1): a channel as wide
// as the river mouth, running a little inland from the shore, so the river ends in open
// water on both sides of the hex edge instead of half over sand.
float mouth_cut(vec2 p) {
	float best = 0.0;
	for (int i = 0; i < 32; i++) {
		if (i >= mouth_count) {
			break;
		}
		vec2 rel = p - mouths[i].xy;
		float hw = max(length(mouths[i].zw), 1.0);  // the river's half-width at the shore
		vec2 d = mouths[i].zw / hw;
		float along = dot(rel, d);
		float perp = abs(rel.x * d.y - rel.y * d.x);
		// starts under the river a little inland as wide as its water, then flares out like a
		// trumpet towards the sea, so the banks run smoothly into the coastline
		float t = clamp((along + hex_size * 0.6) / (hex_size * 0.9), 0.0, 1.0);
		float half_w = hw * (0.95 + 2.0 * t * t);
		float side = 1.0 - smoothstep(half_w * 0.75, half_w * 1.25 + hex_size * 0.06, perp);
		float reach = smoothstep(-hex_size * 0.6, -hex_size * 0.35, along) * (1.0 - smoothstep(hex_size * 0.15, hex_size * 0.4, along));
		best = max(best, reach * side);
	}
	return best;
}


// The sea as the water hexes draw it (shaders/water.gdshader, with a water texture).
vec3 sea_colour(vec2 world_p) {
	vec2 p = world_p / 38.0;
	float t = TIME * 0.5;
	float w = sin(p.x * 1.9 + t * 1.3 + vnoise(p * 0.7 + t * 0.1) * 4.0)
		* sin(p.y * 2.5 - t + vnoise(p * 1.3 - t * 0.15) * 3.0);
	return mix(water_colour(world_p, TIME), vec3(0.85, 0.95, 1.0), smoothstep(0.5, 0.95, w) * 0.1);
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
	vec4 da = hexdata(A);
	vec4 db = hexdata(B);
	vec4 dc = hexdata(C);
	w = w * w * (3.0 - 2.0 * w);
	w /= (w.x + w.y + w.z);
	// deep ocean: r = 1 on deep water hexes (a = 0); blended between hex centres and
	// roughened with noise, so the dark water fades in softly as in Civ
	float dval = (1.0 - da.a) * da.r * w.x + (1.0 - db.a) * db.r * w.y + (1.0 - dc.a) * dc.r * w.z;
	float dn = fbm(world / 70.0 + 13.7) - 0.5;
	float deepf = smoothstep(0.3, 0.8, dval + dn * 0.35);
	// coast water gets a light turquoise tint, deep ocean a dark navy one
	vec4 deep_layer = vec4(mix(shallow, deep_col, deepf), mix(coast_alpha, deep_alpha, deepf));
	if (da.a == db.a && db.a == dc.a) {
		if (da.a > 0.5) {
			discard;
		}
	}
	bool open_water = da.a == db.a && db.a == dc.a;  // all water around: only the deep darkening
	if (open_water) {
		vec2 oq = axial_round(vec2(q, r));
		float ov = texelFetch(vis_tex, ivec2(clamp(oq - origin, vec2(0.0), tex_size - 1.0)), 0).r;
		vec4 oc = deep_layer;
		COLOR = vec4(oc.rgb * ov, oc.a);
	} else {
		float land = da.a * w.x + db.a * w.y + dc.a * w.z;
		float n = fbm(world / 38.0) - 0.5;
		// the noise fades out where no land is near, so this side matches the open-water
		// triangles beside it exactly (otherwise a straight line shows along their edge)
		float fl = land + n * 0.42 * smoothstep(0.0, 0.25, land);
		// the beach opens where a river runs into the sea: land there is pushed down to shallow
		// water, water that is already there stays as it is (so the cut leaves no edges at sea)
		fl = mix(fl, min(fl, 0.4), mouth_cut(world));
		vec2 own_qr = axial_round(vec2(q, r));
		float own = hexdata(own_qr).a;
		float vis = texelFetch(vis_tex, ivec2(clamp(own_qr - origin, vec2(0.0), tex_size - 1.0)), 0).r;
		float lw = da.a * w.x + db.a * w.y + dc.a * w.z;
		vec3 land_col = (da.rgb * da.a * w.x + db.rgb * db.a * w.y + dc.rgb * dc.a * w.z) / max(lw, 0.001);
		float wave = sin(TIME * 1.6 + n * 18.0) * 0.015;
		vec4 outc = vec4(0.0);
		if (fl >= 0.5) {
			// land side: sand at the waterline, fading into the terrain colour
			float beach = 1.0 - smoothstep(0.62, 0.8, fl);  // solid sand first, then fading into the terrain
			if (own < 0.5) {
				outc = vec4(mix(land_col, sand, beach), 1.0);
			} else {
				outc = vec4(sand, beach * 0.85);
			}
		} else {
			// water side: foam line, then light shallows fading into deep water
			// foam runs right up to the sand (a gap before it showed as a dark dotted line)
			float foam = smoothstep(0.43 + wave, 0.49 + wave, fl);
			float sh = smoothstep(0.12, 0.5, fl);
			vec3 col = mix(shallow, vec3(0.92, 0.97, 1.0), foam * 0.8);
			if (own > 0.5) {
				// water reaching into a land hex: built exactly like the water hexes beside it
				// (the sea of water_fx, then the coast/deep tint, then shallows and foam), so no
				// straight line shows along the hex edge
				vec3 sea = has_water_tex ? sea_colour(world) : shallow * 0.82;
				sea = mix(sea, deep_layer.rgb, deep_layer.a);
				float a1 = max(sh * 0.6, foam * 0.8);
				outc = vec4(mix(sea, col, a1), 1.0);
			} else {
				// shallows and foam over the (possibly darkened) deep layer
				float a1 = max(sh * 0.6, foam * 0.8);
				float oa = a1 + deep_layer.a * (1.0 - a1);
				vec3 rgb = (col * a1 + deep_layer.rgb * deep_layer.a * (1.0 - a1)) / max(oa, 0.001);
				outc = vec4(rgb, oa);
			}
		}
		outc.rgb *= vis;
		COLOR = outc;
	}
}
