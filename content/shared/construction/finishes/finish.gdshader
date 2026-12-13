shader_type spatial;
uniform sampler2D aggregate : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color;
uniform int finish;
varying vec3 world;
varying vec3 axis;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	axis = abs(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 plane = axis.y > max(axis.x,axis.z) ? world.xz : vec2(axis.x > axis.z ? world.z : world.x,world.y);
	vec3 grain = texture(aggregate,plane * 0.62).rgb;
	float fleck = clamp(grain.g * 1.65,0.0,1.0);
	ROUGHNESS = 0.91;
	ALBEDO = tint * (0.55 + fleck * 0.71);
	if (finish == 1) {
		// Cast concrete with vertical form lines and tie holes.
		vec2 panel = fract(plane / vec2(0.48,0.65));
		float joint = 1.0 - smoothstep(0.0,0.021,min(panel.x,1.0-panel.x));
		float tie = 1.0 - smoothstep(0.018,0.04,length(panel-vec2(0.22,0.53)));
		ALBEDO *= 1.0 - (joint * 0.23 + tie * 0.57) * (1.0-smoothstep(0.01,0.04,fwidth(plane.x)));
	} else if (finish == 2) {
		// Fired masonry. Individual units are modeled with recessed joints.
		ALBEDO *= 0.75 + 0.52 * texture(aggregate,plane * 2.9).r;
	} else if (finish == 3 || finish == 4) {
		// Galvanized tube or painted steel.
		float chip = smoothstep(0.77,0.93,texture(aggregate,plane * 1.54).r);
		ALBEDO = mix(tint * (0.79 + 0.35 * fleck), vec3(0.32,0.29,0.23),chip);
		METALLIC = finish == 3 ? 0.72 : 0.35;
		ROUGHNESS = 0.32 + fleck * 0.22;
	} else if (finish == 5) {
		// Raised diamond tread, filtered out before the ribs become subpixel.
		vec2 rib = vec2(plane.x+plane.y,plane.x-plane.y) * 24.0;
		float web = max(cos(rib.x * TAU),cos(rib.y * TAU));
		float detail = 1.0 - smoothstep(0.19,0.58,length(fwidth(rib)));
		float raised = smoothstep(0.58,0.92,web) * detail;
		ALBEDO = tint * (0.72+0.36*fleck+0.33*raised);
		METALLIC = 0.66;
		ROUGHNESS = 0.5 - 0.23 * raised;
	}
}
