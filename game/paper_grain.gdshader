shader_type canvas_item;
render_mode blend_mul;
// Broad, faint paper grain as a screen-space multiply overlay
// (Grok's range: ~0.08-0.15 effective). Two blotchy octaves plus a
// whisper of fine fibre; no per-tile shaders anywhere.
uniform float strength : hint_range(0.0, 0.3) = 0.12;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec2 p = UV * vec2(320.0, 180.0);
	float n = vnoise(p) * 0.55 + vnoise(p * 3.7) * 0.30 + vnoise(p * 11.0) * 0.15;
	float g = 1.0 - strength * (1.0 - n);
	COLOR = vec4(vec3(g), 1.0);
}
