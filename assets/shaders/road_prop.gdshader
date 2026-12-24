shader_type spatial;
// Man-made roadside props and bark. COLOR = paint (sRGB) times instance tint,
// UV2.x = emission strength, UV2.y = metalness. Weathering comes from noise, so nothing is one flat colour.
render_mode diffuse_burley, specular_schlick_ggx;

uniform float glow = 1.0;
uniform float grime = 0.55;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain_nrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;

varying vec3 wpos;
varying vec3 wnrm;
varying float hgt;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	hgt = VERTEX.y;
}

void fragment() {
	vec3 n = normalize(wnrm);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec3 p = wpos * vec3(1.0, 0.35, 1.0);
	float a = texture(noise_tex, p.zy * 0.35).r * w.x + texture(noise_tex, p.xz * 0.35).r * w.y + texture(noise_tex, p.xy * 0.35).r * w.z;
	float b = texture(noise_tex, p.zy * 2.3).r * w.x + texture(noise_tex, p.xz * 2.3).r * w.y + texture(noise_tex, p.xy * 2.3).r * w.z;
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float g = smoothstep(0.42, 0.72, a * 0.6 + b * 0.4) * grime;
	c = mix(c * (0.80 + b * 0.40), c * vec3(0.42, 0.36, 0.30), g);
	c = mix(c, vec3(0.13, 0.11, 0.09), (1.0 - smoothstep(0.0, 0.6, hgt)) * 0.35 * grime);
	vec3 na = vec3(texture(grain_nrm, p.zy * 0.8).xy * 2.0 - 1.0, 0.0);
	vec3 nb = vec3(texture(grain_nrm, p.xy * 0.8).xy * 2.0 - 1.0, 0.0);
	vec3 bn = normalize(n + (vec3(0.0, na.y, na.x) * w.x + vec3(nb.x, nb.y, 0.0) * w.z) * 0.35);
	NORMAL = normalize((VIEW_MATRIX * vec4(bn, 0.0)).xyz);
	ALBEDO = min(c, vec3(1.0));
	METALLIC = UV2.y * (1.0 - g);
	ROUGHNESS = mix(0.88, 0.42, UV2.y) + g * 0.25;
	SPECULAR = 0.4;
	EMISSION = pow(COLOR.rgb, vec3(2.2)) * UV2.x * glow;
}
