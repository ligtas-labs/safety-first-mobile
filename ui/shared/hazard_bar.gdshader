shader_type canvas_item;

uniform float progress : hint_range(0.0, 1.0) = 0.25;

void fragment() {
	// Scrolling yellow-and-black construction hazard chevron stripes
	float stripe_pos = (UV.x * 16.0 - abs(UV.y - 0.5) * 2.2) - TIME * 1.4;
	float stripe = step(0.5, fract(stripe_pos));
	vec3 hazard_yellow = vec3(0.99, 0.76, 0.06);
	vec3 hazard_black = vec3(0.08, 0.09, 0.11);
	vec3 filled = mix(hazard_black, hazard_yellow, stripe);
	vec3 track = mix(vec3(0.10, 0.13, 0.18), vec3(0.14, 0.18, 0.24), stripe * 0.35);
	float mask = step(UV.x, progress);
	// Subtle vertical bevel sheen
	float sheen = 0.90 + 0.16 * (1.0 - abs(UV.y * 2.0 - 1.0));
	COLOR = vec4(mix(track, filled, mask) * sheen, 1.0);
}
