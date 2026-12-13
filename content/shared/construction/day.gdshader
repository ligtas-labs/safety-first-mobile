shader_type sky;
uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;


void sky() {
	float altitude = max(EYEDIR.y, 0.0);
	vec3 clear = mix(vec3(0.52,0.71,0.93), vec3(0.095,0.34,0.71), smoothstep(0.0,0.62,altitude));
	vec2 uv = EYEDIR.xz * 0.24 / (altitude + 0.14);
	float density = texture(clouds, uv).r;
	float cover = smoothstep(0.46,0.65,density) * smoothstep(0.02,0.19,altitude);
	COLOR = mix(clear, vec3(0.93,0.94,0.95) * (0.66 + density * 0.54), cover);
}
