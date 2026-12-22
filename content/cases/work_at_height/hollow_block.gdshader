shader_type spatial;

uniform sampler2D aggregate : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 world;
varying vec3 face;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = abs(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 surface = face.y > 0.5 ? world.xz : vec2(face.x > 0.5 ? world.z : world.x, world.y);
	float grain = texture(aggregate, surface * 0.83).g;
	vec2 course = surface / vec2(0.4, 0.2);
	course.x += mod(floor(course.y), 2.0) * 0.5;
	vec2 edge = (0.5 - abs(fract(course) - 0.5)) * vec2(0.4, 0.2);
	float distance_to_joint = min(edge.x, edge.y) + (grain - 0.5) * 0.009;
	float joint = 1.0 - smoothstep(0.003, 0.008 + fwidth(surface.y), distance_to_joint);
	float shade = fract(sin(dot(floor(course), vec2(33.11, 78.27))) * 4375.3);
	vec3 block = vec3(0.49, 0.475, 0.435) * (0.53 + grain * 0.8 + shade * 0.23);
	ALBEDO = mix(block, vec3(0.26, 0.25, 0.22) * (0.8 + grain), joint);
	ROUGHNESS = 0.95;
}
