shader_type spatial;
render_mode blend_mix, depth_draw_never;

uniform vec2 step_point = vec2(0.0);
uniform float age = 2.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = length(p) + 0.045 * sin(12.0*p.x+3.0*p.y) + 0.036*cos(18.0*p.y);
	if (edge > 0.96) discard;
	vec2 grid = p * 3.2;
	vec2 tile = floor(grid);
	vec2 jitter = fract(sin(vec2(dot(tile, vec2(24.7, 49.3)), dot(tile, vec2(11.7, 18.9)))) * 345.6);
	vec2 cell = fract(grid) - 0.5 + (jitter - 0.5) * .36;
	float pulse = fract(TIME * (.85 + jitter.x * .5) + jitter.y);
	float drops = (1.0 - smoothstep(.0, .04, abs(length(cell)-pulse*.32))) * (1.0-pulse);
	float radius = length(p - step_point);
	float wave = sin(47.0*radius-age*16.0)*exp(-8.0*abs(radius-age*.75))*max(1.0-age,0.0);
	float crest = sin(p.y*32.0+TIME*1.8+sin(p.x*18.0+TIME));
	NORMAL = normalize(NORMAL + TANGENT * (.035*crest + .13*wave*p.x + .16*drops*cell.x) + BINORMAL * (.11*wave*p.y + .16*drops*cell.y));
	float ripple = .5 + .5*sin(21.0*p.y + 2.3*crest + sin(p.x*14.0 + TIME*1.12));
	float highlight = smoothstep(.58, .99, ripple) * smoothstep(-.85, .32, -p.y);
	float rim = pow(1.0-clamp(dot(NORMAL, VIEW),0.0,1.0), 3.0);
	ALBEDO = mix(vec3(.07,.10,.11), vec3(.42,.58,.69), .12+rim);
	EMISSION = vec3(.47,.65,.78)*(.18+rim*.59+.52*drops+.35*max(wave,.0)+.13*highlight + .17*smoothstep(.81,.92,edge));
	ROUGHNESS = .105;
	SPECULAR = .87;
	ALPHA = (.42+.38*rim+.09*drops)*(1.0-smoothstep(.86,.96,edge));
}
