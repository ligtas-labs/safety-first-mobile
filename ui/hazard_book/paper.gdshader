shader_type canvas_item;

uniform float depth : hint_range(0.0, 0.25) = 0.12;

void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	float curve = 4.0 * x * (1.0 - x);
	float top = UV.y - 0.026 * (1.0 - curve);
	float bottom = 1.0 - UV.y - 0.016 * curve;
	float edge = min(0.88 * (1.0 - x), bottom);
	float binding = 1.0 - smoothstep(0.0, 0.065, edge);
	float grain = fract(dot(floor(FRAGCOORD.xy), vec2(0.75488, 0.56984)));
	COLOR.rgb *= 1.0 - depth * binding - grain * 0.016;
	float sheets = 1.0 - smoothstep(0.018, 0.021, edge);
	float stripe = smoothstep(0.28, 0.69, fract(edge * 156.0));
	COLOR.rgb = mix(COLOR.rgb, mix(vec3(0.55,0.43,0.29),vec3(0.96,0.89,0.73),stripe), sheets);
	COLOR.a *= smoothstep(-0.003, 0.0, top);
}
