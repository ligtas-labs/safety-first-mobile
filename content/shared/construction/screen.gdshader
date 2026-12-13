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
		float ridge = sin(UV.x * 520.0);
		float wear = smoothstep(0.78,1.0,UV.y + 0.035 * ridge);
		ALBEDO = mix(vec3(0.12,0.28,0.37), vec3(0.42,0.24,0.13),wear) * (0.85 + 0.14 * ridge);
	} else {
		vec2 cell = fract(UV * vec2(86.0,64.0));
		if (cell.x > 0.55 && cell.y > 0.55) discard;
		ALBEDO = vec3(0.025,0.265,0.18) * (0.86 + 0.14*sin(UV.x*64.0));
	}
	ROUGHNESS = 0.81;
}
