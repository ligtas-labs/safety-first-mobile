shader_type canvas_item;

uniform float blur_radius : hint_range(0.0, 6.0) = 1.6;
uniform vec4 tint_color : source_color = vec4(0.05, 0.09, 0.15, 0.34);

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE * blur_radius;
	vec4 c = texture(TEXTURE, UV) * 0.36;
	c += texture(TEXTURE, UV + vec2( px.x,  px.y)) * 0.16;
	c += texture(TEXTURE, UV + vec2(-px.x,  px.y)) * 0.16;
	c += texture(TEXTURE, UV + vec2( px.x, -px.y)) * 0.16;
	c += texture(TEXTURE, UV + vec2(-px.x, -px.y)) * 0.16;
	COLOR = vec4(mix(c.rgb, tint_color.rgb, tint_color.a), 1.0);
}
