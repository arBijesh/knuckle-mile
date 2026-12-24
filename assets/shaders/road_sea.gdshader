shader_type spatial;
render_mode specular_schlick_ggx, diffuse_burley;

uniform vec3 deep : source_color = vec3(0.07, 0.15, 0.19);
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float waves(vec2 p) {
	return texture(noise_tex, p * 0.006 + TIME * vec2(0.0030, 0.0020)).r * 2.4
		+ texture(noise_tex, p * vec2(0.021, 0.016) + TIME * vec2(0.007, 0.004)).r
		+ texture(noise_tex, p * 0.071 - TIME * vec2(0.013, -0.008)).r * 0.35;
}

void fragment() {
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float e = 0.6 + dist * 0.004;
	float h0 = waves(wpos.xz);
	float hx = waves(wpos.xz + vec2(e, 0.0));
	float hz = waves(wpos.xz + vec2(0.0, e));
	float amp = mix(1.9, 0.8, smoothstep(40.0, 900.0, dist));
	vec3 n = normalize(vec3((h0 - hx) * amp / e, 1.0, (h0 - hz) * amp / e));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float foam = smoothstep(2.35, 2.55, h0) * texture(noise_tex, wpos.xz * 0.35).r * (1.0 - smoothstep(150.0, 700.0, dist));
	ALBEDO = mix(deep, vec3(0.75), foam * 0.7);
	ROUGHNESS = mix(mix(0.07, 0.24, smoothstep(50.0, 1200.0, dist)), 0.7, foam);
	SPECULAR = 0.5;
}
