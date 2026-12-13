shader_type spatial;
render_mode cull_disabled;
uniform bool fence = false;

void vertex() {
	if (!fence) {
		VERTEX.z += sin(TIME * 1.4 + VERTEX.x * 1.7) * 0.065 * sin(UV.y * PI);
	}
}

void fragment() {
	if (fence) {
		float ridge = sin(UV.x * 520.0) * (1.0 - smoothstep(1.0,3.0,fwidth(UV.x)*520.0));
		float wear = smoothstep(0.78,1.0,UV.y + 0.035 * ridge);
		ALBEDO = mix(vec3(0.12,0.28,0.37), vec3(0.42,0.24,0.13),wear) * (0.85 + 0.14 * ridge);
	} else {
		vec2 thread = UV * vec2(142.0,120.0);
		vec2 detail = 1.0 - smoothstep(vec2(0.15),vec2(0.55),fwidth(thread));
		vec2 weave = cos(thread * TAU) * detail;
		float seam = smoothstep(0.93,1.0,cos(UV.y * TAU * 3.0));
		float folds = sin(UV.x * 39.0 + UV.y * 3.0) * 0.095;
		ALBEDO = vec3(0.017,0.21,0.135) * (0.91 + folds + 0.12*(weave.x+weave.y) - 0.38*seam);
	}
	ROUGHNESS = 0.81;
}
