shader_type spatial;
render_mode cull_disabled;
uniform sampler2D patina : repeat_enable,filter_linear_mipmap_anisotropic;
varying vec3 site;
varying vec3 face;
uniform bool fence = false;

void vertex() {
	site = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	face = abs(MODEL_NORMAL_MATRIX * NORMAL);
	if (!fence) {
		VERTEX.z += sin(TIME * 1.4 + VERTEX.x * 1.7) * 0.065 * sin(UV.y * PI);
	}
}

void fragment() {
	if (fence) {
		vec2 wall = vec2(face.x > face.z ? site.z : site.x,site.y);
		float x = wall.x * 7.0;
		float fine = 1.0 - smoothstep(0.16,0.57,fwidth(x));
		float rib = smoothstep(0.22, 0.38, abs(fract(x) - 0.5));
		float ridge = (rib - 0.4) * fine;
		float post = (1.0 - smoothstep(0.025, 0.04, abs(mod(wall.x + 1.0, 2.0) - 1.0))) * fine;
		float dirt = texture(patina,wall * vec2(0.32,0.15)).r;
		float drip = texture(patina,wall * vec2(1.8,0.12)).g;
		float base = 1.0 - smoothstep(-0.15,1.1,wall.y);
		float seam = 1.0 - smoothstep(0.001,0.017,abs(fract(wall.x/2.0+0.5)-0.5));
		float rust = smoothstep(0.79,1.14,dirt*0.59+drip*0.57+base*0.36+seam*0.17);
		float bolt = 1.0 - smoothstep(0.013,0.024,length(fract(wall*vec2(2.0,1.0))-vec2(0.5,0.25)));
		vec3 paint = mix(vec3(0.04,0.22,0.42),vec3(0.11,0.39,0.59),dirt);
		ALBEDO = mix(paint,vec3(0.36,0.123,0.043),rust) * (0.88 + 0.28*ridge - (0.35*seam+0.45*bolt)*fine);
		ALBEDO = mix(ALBEDO, vec3(0.51, 0.58, 0.61) * (0.83 + 0.17 * dirt), post);
		METALLIC = mix(0.32, 0.65, post);
	} else {
		vec2 thread = UV * vec2(142.0,120.0);
		vec2 detail = 1.0 - smoothstep(vec2(0.15),vec2(0.55),fwidth(thread));
		vec2 weave = cos(thread * TAU) * detail;
		float seam = smoothstep(0.93,1.0,cos(UV.y * TAU * 3.0));
		float folds = sin(UV.x * 39.0 + UV.y * 3.0) * 0.095;
		ALBEDO = vec3(0.007,0.29,0.169) * (0.91 + folds + 0.12*(weave.x+weave.y) - 0.38*seam);
	}
	ROUGHNESS = 0.81;
}
