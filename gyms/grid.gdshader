shader_type spatial;

uniform float rain = 0.0;
varying vec2 floor_pos;

void vertex() {
	floor_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float line_grid(vec2 p) {
	vec2 lines = abs(fract(p + .5) - .5) / max(fwidth(p), vec2(.0001));
	return 1.0 - smoothstep(.0, .95, min(lines.x, lines.y));
}

void fragment() {
	float fade = 1.0 - smoothstep(12.0, 38.0, length(VERTEX));
	vec3 base = vec3(.39, .45, .50);
	float grid = line_grid(floor_pos) * .075 + line_grid(floor_pos / 5.0) * .16;
	ALBEDO = (base - grid * fade) * (1.0 - rain * .4);
	ROUGHNESS = .94 - rain * .57;
}
