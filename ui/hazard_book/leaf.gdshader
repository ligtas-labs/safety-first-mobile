shader_type canvas_item;

// The outer edge lifts first. At halfway the sheet hides the whole
// reading column, allowing one content swap without a screen copy.
uniform float progress : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float t = progress;
	float lift = 4.0 * t * (1.0 - t);
	float y = UV.y;
	// Follow the same curved silhouette as the paper underneath.
	float x = 2.0 * abs(UV.x - 0.5);
	float curve = 4.0 * x * (1.0 - x);
	float top = y - 0.026 * (1.0 - curve);
	float bottom = 1.0 - y - 0.016 * curve;
	float bounds = smoothstep(-0.002, 0.0, min(top, bottom));
	float bend = (0.14 * (0.5 - y) + 0.15 * y * (1.0 - y)) * lift;
	float front = 1.0 - 1.28 * t + bend;
	float back = 1.0 - 1.23 * max(0.0, 2.0 * t - 1.0) + bend * 0.65 + 0.08 * lift;
	float edge = min(UV.x - front, back - UV.x);
	float paper = smoothstep(-0.001, 0.001, edge);
	float shadow = smoothstep(-0.095 * lift - 0.001, 0.0, edge);
	float radius = 0.012 + 0.14 * lift;
	float roll = clamp((UV.x - front) / radius, 0.0, 1.0);
	float rim = smoothstep(0.0, 0.24, roll) * (1.0 - smoothstep(0.24, 1.0, roll));
	float shade = 0.94 + 0.06 * y - 0.32 * (1.0 - roll) + 0.22 * rim;
	shade -= 0.12 * (1.0 - smoothstep(0.0, radius, back - UV.x));
	vec3 sheet = vec3(1.0, 0.966, 0.864) * shade;
	COLOR = vec4(mix(vec3(0.13, 0.09, 0.05), sheet, paper), bounds * max(paper, 0.38 * shadow * lift));
}
