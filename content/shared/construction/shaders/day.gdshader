shader_type sky;
uniform bool show_clouds = true;
uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;
uniform float wind_speed : hint_range(0.0, 0.05) = 0.009;

void sky() {
	float altitude = max(EYEDIR.y, 0.0);
	vec3 horizon = vec3(0.68, 0.80, 0.94);
	vec3 zenith = vec3(0.10, 0.36, 0.74);
	vec3 clear = mix(horizon, zenith, smoothstep(0.0, 0.68, altitude));

	float sun_dot = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
	vec3 glow = vec3(0.22, 0.17, 0.09) * pow(sun_dot, 16.0);
	if (show_clouds) {
		// Two lightweight drifting cloud layers using TIME (2 texture lookups total).
		vec2 base_uv = EYEDIR.xz * 0.22 / (altitude + 0.16);
		vec2 drift_main = vec2(TIME * wind_speed, TIME * wind_speed * 0.35);
		vec2 drift_wisp = vec2(TIME * wind_speed * 1.65, -TIME * wind_speed * 0.45);

		float n1 = texture(clouds, base_uv + drift_main).r;
		float n2 = texture(clouds, base_uv * 2.15 + drift_wisp).r;
		float density = n1 * 0.68 + n2 * 0.32;

		float horizon_fade = smoothstep(0.02, 0.22, altitude);
		float cover = smoothstep(0.44, 0.68, density) * horizon_fade;

		// Soft cloud volume shading (brighter sun-lit crests, cooler undersides).
		float puff = smoothstep(0.46, 0.78, n1 * 0.6 + n2 * 0.4);
		vec3 cloud_shadow = vec3(0.70, 0.77, 0.86);
		vec3 cloud_lit = vec3(0.98, 0.98, 0.97);
		vec3 cloud_col = mix(cloud_shadow, cloud_lit, puff);

		// Subtle sun glow near the primary directional light.
		cloud_col += vec3(0.14, 0.11, 0.06) * pow(sun_dot, 6.0);
		clear += glow * (1.0 - cover * 0.7);

		COLOR = mix(clear, cloud_col, cover * 0.92);
	} else {
		COLOR = clear + glow;
	}
}
