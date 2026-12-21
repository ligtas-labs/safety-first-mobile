shader_type spatial;
render_mode cull_back;
uniform sampler2D slab : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D soil : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float rain = 0.0;
uniform bool projected_lights = false;
// Site-space XZ positions of the paired floodlight banks.
uniform vec4 lamp_banks;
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
	vec3 paving = texture(slab, yard * 0.21).rgb * concrete * 1.95;
	vec3 dust = texture(soil, yard * 0.145).rgb;
	float wear = smoothstep(0.21,0.63,dust.r + abs(yard.x) * 0.028);
	vec3 ground = mix(paving, mix(dust, vec3(0.55,0.43,0.30), 0.27), 0.18 + wear * 0.56);
	ALBEDO = mix(ground, vec3(0.97,0.68,0.13), paint * smoothstep(0.05, 0.32, grain));
	float wet = rain * smoothstep(0.15,0.55,dust.g + paving.r * 0.5);
	ALBEDO *= 1.0 - 0.36 * wet;
	ROUGHNESS = mix(0.92,0.54,wet);
	if (projected_lights) {
		// Use the nearer lamp on each bank. The elongated falloff follows the beam.
		vec2 dx = abs(yard.x - lamp_banks.xz);
		vec2 dz = abs(yard.y - lamp_banks.yw);
		float across = min(dx.x, dx.y);
		float along = min(dz.x, dz.y);
		vec2 offset = vec2((across - 4.6) * 0.14, along * 0.17);
		float pool = max(0.0, 1.0 - dot(offset, offset));
		EMISSION = (ALBEDO + vec3(0.08)) * vec3(1.0, 0.88, 0.70) * pool * pool * (0.88 + 0.12 * wet);
	}
}
