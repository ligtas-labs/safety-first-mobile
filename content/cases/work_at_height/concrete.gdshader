shader_type spatial;

// World projection keeps the aggregate continuous across separate treads and panels.
uniform sampler2D cast_mix : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D fines : source_color, repeat_enable, filter_linear_mipmap;
uniform bool formed = false;
uniform float scale_m = 2.8;
uniform float brightness = 1.0;
varying vec3 world;
varying vec3 axis;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	axis = abs(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	bool flat_face = axis.y > max(axis.x, axis.z);
	bool side = axis.x > axis.z;
	vec2 plane = flat_face ? world.xz : vec2(side ? world.z : world.x, world.y);
	vec2 uv = plane / scale_m;
	vec3 stone = texture(cast_mix, uv).rgb;
	float grit = texture(fines, plane * 1.86).g;
	vec2 bump = texture(relief, uv).rg * 2.0 - 1.0;
	float lightness = brightness * (0.83 + 0.35 * grit);
	if (formed && !flat_face) {
		// Plywood imprint, lift seams and paired tie recesses on vertical pours.
		vec2 pitch = vec2(1.22, 1.6);
		vec2 cell = fract(plane / pitch);
		vec2 edge = min(cell, 1.0 - cell) * pitch;
		float seam = min(edge.x, edge.y) + 0.004 * (grit - 0.5);
		float hole = length(edge - vec2(0.21, 0.32));
		float aa = max(0.001, length(fwidth(plane)) * 0.55);
		float detail = 1.0 - smoothstep(0.01, 0.05, aa);
		lightness *= 1.0 - detail * (0.23 * (1.0 - smoothstep(0.002, 0.005 + aa, seam))
			+ 0.61 * (1.0 - smoothstep(0.011, 0.018 + aa, hole)));
		lightness *= 0.88 + 0.22 * texture(fines, plane * vec2(0.67, 0.085)).r;
	}
	vec3 slope = flat_face ? vec3(bump.x, 0.0, bump.y) :
		(side ? vec3(0.0, bump.y, bump.x) : vec3(bump, 0.0));
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * slope * 0.52);
	ALBEDO = stone * vec3(1.075, 1.0, 0.99) * lightness;
	ROUGHNESS = 0.96 - 0.14 * grit;
}
