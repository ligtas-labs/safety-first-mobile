shader_type spatial;
render_mode blend_mix, depth_draw_never;

uniform vec2 step_point = vec2(0.0);
uniform float age = 2.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = length(p) + 0.045 * sin(12.0*p.x+3.0*p.y) + 0.036*cos(18.0*p.y);
	if (edge > 0.96) discard;
	vec2 cell = fract(p*3.0) - 0.5;
	float pulse = fract(TIME * 1.1 + dot(floor(p*3.0), vec2(.45,.37)));
	float drops = (1.0 - smoothstep(.0, .04, abs(length(cell)-pulse*.48))) * (1.0-pulse);
	float radius = length(p - step_point);
	float wave = sin(47.0*radius-age*16.0)*exp(-8.0*abs(radius-age*.75))*max(1.0-age,0.0);
	float crest = sin(p.y*32.0+TIME*1.8+sin(p.x*18.0+TIME));
	NORMAL = normalize(NORMAL + vec3(.025*crest, .065*wave+.04*drops, .02*crest));
	float rim = pow(1.0-clamp(dot(NORMAL, VIEW),0.0,1.0), 3.0);
	ALBEDO = mix(vec3(.12,.16,.17), vec3(.41,.61,.76), .3+rim);
	EMISSION = vec3(.47,.65,.78)*(.21+rim*.52+.42*drops+.35*max(wave,.0));
	ROUGHNESS = .105;
	SPECULAR = .87;
	ALPHA = (.42+.38*rim+.09*drops)*(1.0-smoothstep(.86,.96,edge));
}
