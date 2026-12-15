shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

void vertex() {
	VERTEX.z += sin(TIME * 1.4 + VERTEX.x * 1.7) * 0.065 * sin(UV.y * PI);
}

void fragment() {
	vec2 thread = UV * vec2(128.0, 108.0);
	vec2 detail = 1.0 - smoothstep(vec2(0.16), vec2(0.56), fwidth(thread));
	vec2 weave = cos(thread * TAU) * detail;
	float grid_x = smoothstep(0.18, 0.58, cos(thread.x * TAU));
	float grid_y = smoothstep(0.18, 0.58, cos(thread.y * TAU));
	float strand = max(grid_x, grid_y);
	float seam = smoothstep(0.92, 1.0, cos(UV.y * TAU * 3.0));
	float border = max(
		1.0 - smoothstep(0.0, 0.025, min(UV.x, 1.0 - UV.x)),
		1.0 - smoothstep(0.0, 0.025, min(UV.y, 1.0 - UV.y))
	);
	float folds = sin(UV.x * 39.0 + UV.y * 3.0) * 0.095;
	ALBEDO = vec3(0.02, 0.34, 0.19) * (0.92 + folds + 0.14 * (weave.x + weave.y) - 0.32 * seam);
	ALPHA = clamp(mix(0.32, 0.90, max(strand * 0.72, max(seam * 0.85, border))), 0.28, 0.95);
	ROUGHNESS = 0.82;
}
