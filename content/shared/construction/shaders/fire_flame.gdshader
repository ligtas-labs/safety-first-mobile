shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;

uniform float intensity : hint_range(0.0, 2.0) = 1.0;
uniform float speed : hint_range(0.5, 6.0) = 2.6;
uniform vec4 core_color : source_color = vec4(1.0, 0.96, 0.72, 1.0);
uniform vec4 mid_color : source_color = vec4(1.0, 0.48, 0.06, 1.0);
uniform vec4 tip_color : source_color = vec4(0.86, 0.14, 0.02, 1.0);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm2(vec2 p) {
	// Lightweight 2-octave turbulence for 30+ FPS on mobile Mali/Adreno GLES3.
	return noise(p) * 0.65 + noise(p * 2.15 + vec2(1.7, 3.1)) * 0.35;
}

void vertex() {
	float sway = sin(TIME * 7.5 + VERTEX.y * 4.5 + VERTEX.x * 3.0) * 0.06 * max(0.0, 1.0 - UV.y) * intensity;
	VERTEX.x += sway;
	VERTEX.z += cos(TIME * 6.2 + VERTEX.y * 4.0) * 0.04 * max(0.0, 1.0 - UV.y) * intensity;
}

void fragment() {
	// UV.y = 1.0 at bottom base of quad, 0.0 at top flame tip.
	float h = clamp(1.0 - UV.y, 0.0, 1.0);
	float x_dist = abs(UV.x - 0.5) * 2.0;
	float turb = fbm2(vec2(UV.x * 3.8, UV.y * 3.4 + TIME * speed));

	// Strictly ascending smoothstep edges (GLSL ES 3.0 spec safe on mobile GPUs!).
	float width_limit = max(0.08, mix(0.88, 0.10, pow(h, 0.85)) * clamp(intensity, 0.15, 1.5));
	float shape = 1.0 - smoothstep(width_limit * 0.18, width_limit, x_dist + (turb - 0.46) * 0.50);
	float height_fade = smoothstep(0.0, 0.16, h) * (1.0 - smoothstep(0.30, 1.0, h + (turb - 0.50) * 0.34));
	float mask = clamp(shape * height_fade * clamp(intensity, 0.0, 1.4), 0.0, 1.0);

	vec3 col = mix(tip_color.rgb, mid_color.rgb, smoothstep(0.15, 0.58, mask));
	col = mix(col, core_color.rgb, smoothstep(0.55, 0.92, mask * (1.0 - h * 0.65)));

	ALBEDO = col;
	ALPHA = mask * 0.95;
}
