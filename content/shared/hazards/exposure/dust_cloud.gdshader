shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform sampler2D wisp : source_color, filter_linear_mipmap, repeat_disable;

void vertex() {
	// Preserve the particle rotation, but cap its projected size near the lens.
	vec3 center = MODELVIEW_MATRIX[3].xyz;
	float scale = min(length(MODEL_MATRIX[0].xyz), max(-center.z, 0.0) * 0.55);
	float angle = INSTANCE_CUSTOM.x;
	mat2 spin = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
	vec2 offset = spin * VERTEX.xy * scale;
	POSITION = PROJECTION_MATRIX * vec4(center + vec3(offset, 0.0), 1.0);
}

void fragment() {
	vec4 dust = texture(wisp, UV) * COLOR;
	ALBEDO = dust.rgb;
	ALPHA = dust.a;
}
