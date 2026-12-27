shader_type canvas_item;
render_mode unshaded;

uniform float speed = 0.42;

void fragment() {
	float band = fract(UV.x * 19.0 + UV.y * 0.32 - TIME * speed);
	COLOR.rgb *= mix(0.13, 1.0, smoothstep(0.47, 0.53, band));
}
