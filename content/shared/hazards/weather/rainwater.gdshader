shader_type spatial;
render_mode blend_mix, depth_draw_never;

uniform bool rainfall = true;
uniform vec2 step_point = vec2(0.0);
uniform float age = 2.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = length(p) + .058 * sin(11.0*p.x+3.0*p.y) + .044*cos(16.0*p.y)
		+ .02*sin(29.0*p.x - 20.0*p.y) + .014*cos(42.0*p.y+7.0*p.x);
	if (edge > .99) discard;

	// Static wet edge, with a thinner dark film beyond the reflective pool.
	float pool = 1.0 - smoothstep(.82, .92, edge);
	float meniscus = 1.0 - smoothstep(.0, .024, abs(edge - .86));
	vec2 travel = p - step_point;
	float radius = length(travel);
	float wave = sin(48.0*radius-age*19.0) * exp(-7.0*abs(radius-age*.98)) * max(1.0-age,0.0);
	vec2 slope = travel / max(radius, .01) * wave * .16;
	float drops = 0.0;
	if (rainfall) {
		vec2 grid = p * 3.2;
		vec2 tile = floor(grid);
		vec2 jitter = fract(sin(vec2(dot(tile, vec2(24.7,49.3)), dot(tile, vec2(11.7,18.9)))) * 345.6);
		vec2 cell = fract(grid) - .5 + (jitter - .5) * .36;
		float pulse = fract(TIME * (.85 + jitter.x * .5) + jitter.y);
		drops = (1.0 - smoothstep(.0, .04, abs(length(cell) - pulse*.32))) * (1.0-pulse);
		slope += .3*drops*cell;
	}

	// Ripples break the reflected sky into narrow highlights at grazing angles.
	float swell = sin(p.x*12.0 + sin(p.y*9.0 + TIME) + TIME*.74);
	float crest = sin(p.y*36.0 + 2.8*swell + TIME*1.3);
	slope += vec2(.018*swell, .028*crest + .009*sin(p.y*81.0 + 3.0*swell - TIME));
	NORMAL = normalize(NORMAL + TANGENT*slope.x + BINORMAL*slope.y);
	vec3 reflected = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 sky = mix(vec3(.72,.84,.9), vec3(.21,.44,.67), clamp(reflected.y, 0.0, 1.0));
	float gleam = smoothstep(.9, 1.0, crest) * smoothstep(-.55,.86,-p.y);
	ALBEDO = mix(vec3(.033,.038,.038), vec3(.10,.16,.18), pool);
	EMISSION = pool * (sky * (.39+.61*rim) + vec3(.24*gleam+.35*drops+.34*max(wave,.0))) + vec3(.1*meniscus);
	ROUGHNESS = mix(.56,.09,pool);
	SPECULAR = .8;
	ALPHA = (.34 + pool*(.18 + .34*rim)) * (1.0 - smoothstep(.925,.99,edge));
}
