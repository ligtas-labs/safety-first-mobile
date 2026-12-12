shader_type spatial;
render_mode cull_back;
varying vec2 yard;

void vertex() {
	yard = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float noise_cell(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	vec2 tile = yard / 3.0;
	vec2 seam = abs(fract(tile + 0.5) - 0.5);
	float grain = noise_cell(floor(yard * 42.0));
	float concrete = 0.42 + 0.05 * noise_cell(floor(tile)) + 0.045 * grain;
	concrete *= mix(0.73, 1.0, smoothstep(0.0, 0.007, min(seam.x, seam.y)));
	float lane = 1.0 - smoothstep(0.045, 0.06, abs(abs(yard.x - 8.0) - 1.12));
	float limit = 1.0 - smoothstep(0.06, 0.08, abs(yard.y));
	float paint = max(lane * step(4.0, yard.y), limit * step(abs(yard.x), 3.4));
	ALBEDO = mix(vec3(concrete, concrete * 0.97, concrete * 0.91), vec3(0.97,0.68,0.13), paint * smoothstep(0.05, 0.32, grain));
	ROUGHNESS = 0.92;
}
