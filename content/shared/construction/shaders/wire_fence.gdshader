shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Diamond chain-link wire mesh + steel tube frame rails and vertical posts
	vec2 p = world_pos.xy;
	// 45-degree rotated grid for authentic chain-link diamonds (~9cm spacing)
	float s = 11.0;
	float d1 = abs(fract((p.x + p.y) * s) - 0.5);
	float d2 = abs(fract((p.x - p.y) * s) - 0.5);
	float wire_thickness = 0.085;
	float wire = 1.0 - smoothstep(wire_thickness * 0.65, wire_thickness, min(d1, d2));

	// Steel perimeter rails (top y~3.6, mid y~1.8, bottom y~0.1) & posts every 3.5m
	float h_rail = step(abs(world_pos.y - 3.65), 0.065)
		+ step(abs(world_pos.y - 1.85), 0.045)
		+ step(abs(world_pos.y - 0.12), 0.08);
	float v_post = step(abs(fract(world_pos.x / 3.5 + 0.5) - 0.5) * 3.5, 0.065);
	// Double-leaf vehicle entrance gate piers around X = +-2.8m
	float gate_post = step(abs(abs(world_pos.x) - 2.8), 0.11);
	float solid_steel = clamp(h_rail + v_post + gate_post, 0.0, 1.0);

	float mask = max(wire * 0.92, solid_steel);
	vec3 galv_wire = vec3(0.62, 0.66, 0.70);
	vec3 dark_steel = vec3(0.20, 0.25, 0.30);
	ALBEDO = mix(galv_wire, dark_steel, solid_steel);
	METALLIC = mix(0.65, 0.50, solid_steel);
	ROUGHNESS = mix(0.42, 0.55, solid_steel);
	ALPHA = mask;
	ALPHA_SCISSOR_THRESHOLD = 0.35;
}
