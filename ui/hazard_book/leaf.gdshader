shader_type canvas_item;

// A folded paper edge moves across the reading page only.
uniform float progress : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float arc = 4.0 * progress * (1.0 - progress);
	float x = UV.x + 0.10 * (UV.y - 0.5) * arc;
	float width = max(0.001, 1.16 * arc);
	float edge = 1.0 - progress - 0.5 * width;
	float fold = (x - edge) / width;
	float shadow = smoothstep(-0.26, 0.0, fold) * (1.0 - smoothstep(1.0, 1.25, fold));
	float paper = step(0.0, fold) * step(fold, 1.0);
	float shade = 0.83 + 0.17 * sin(clamp(fold, 0.0, 1.0) * 3.14159);
	COLOR = vec4(mix(vec3(0.21,0.12,0.04), vec3(1.0,0.96,0.84)*shade, paper), max(shadow * 0.34, paper));
}
