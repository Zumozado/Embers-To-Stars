shader_type canvas_item;

uniform float strength = 0.5;

void fragment() {
	vec2 d = (UV - 0.5) * vec2(1.0, 0.85);
	float v = smoothstep(0.42, 0.8, length(d) * 1.25);
	COLOR = vec4(0.03, 0.02, 0.01, v * strength);
}
