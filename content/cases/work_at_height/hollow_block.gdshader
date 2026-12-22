shader_type spatial;

uniform sampler2D aggregate : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 world;
varying vec3 face;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = abs(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 surface = vec2(face.x > 0.5 ? world.z : world.x, world.y);
	float grain = texture(aggregate, surface * 2.2).g;
	vec2 course = surface / vec2(0.4, 0.2);
	course.x += mod(floor(course.y), 2.0) * 0.5;
	vec2 edge = (0.5 - abs(fract(course) - 0.5)) * vec2(0.4, 0.2);
	float aa = clamp(length(fwidth(surface)) * 0.45, 0.001, 0.012);
	float joint_dist = min(edge.x, edge.y) + (grain - 0.5) * 0.012;
	float seam = smoothstep(0.003, 0.007 + aa, joint_dist);
	float bevel = smoothstep(0.006, 0.011 + aa, joint_dist);
	vec2 unit = floor(course);
	float shade = fract(52.982 * fract(dot(unit, vec2(0.06711, 0.00584))));
	float stone = texture(aggregate, surface * 0.71 + shade).r;
	vec3 block = vec3(0.465, 0.439, 0.39) * (0.46 + grain * 0.52 + stone * 0.37 + shade * 0.26);
	vec3 mortar = vec3(0.415, 0.384, 0.33) * (0.72 + grain * 0.61);
	ALBEDO = mix(mortar, block * (0.52 + 0.48 * bevel), seam);
	if (face.y > 0.5) {
		// Two recessed cores on the exposed bed of each unfinished course.
		vec2 top = vec2(world.x, world.z - MODEL_MATRIX[3].z);
		float grit = texture(aggregate, top * 1.6).r;
		vec2 cell = vec2(abs(mod(top.x, 0.2) - 0.1), abs(top.y));
		float rim = max(cell.x - 0.072, cell.y - 0.063) + (grit - 0.5) * 0.008;
		ALBEDO = vec3(0.48, 0.45, 0.4) * (0.73 + grit * 0.52)
			* mix(0.19, 1.0, smoothstep(-0.012, 0.002, rim));
	}
	ROUGHNESS = 0.95;
}
