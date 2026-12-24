shader_type spatial;
// Boulders, stacks and mesas: triplanar rock in world space so neighbours never match.
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain_nrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D rock_nrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float has_rock = 0.0;
uniform float has_rock_n = 0.0;
uniform vec3 rock_mean = vec3(0.5);
uniform float strata = 0.0;
uniform float tile = 2.7;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

vec3 tri(sampler2D t, vec3 p, vec3 w) {
	return texture(t, p.zy).rgb * w.x + texture(t, p.xz).rgb * w.y + texture(t, p.xy).rgb * w.z;
}

vec3 tri_nrm(sampler2D t, vec3 p, vec3 w, vec3 n, float k) {
	vec2 a = (texture(t, p.zy).xy * 2.0 - 1.0) * k;
	vec2 b = (texture(t, p.xz).xy * 2.0 - 1.0) * k;
	vec2 c = (texture(t, p.xy).xy * 2.0 - 1.0) * k;
	return normalize(n + vec3(0.0, a.y, a.x) * w.x + vec3(b.x, 0.0, b.y) * w.y + vec3(c.x, c.y, 0.0) * w.z);
}

void fragment() {
	vec3 n = normalize(wnrm);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	float a = tri(noise_tex, wpos * 0.05, w).r;
	float b = tri(noise_tex, wpos * 0.4, w).r;
	float h = wpos.y + (a - 0.5) * 5.0;
	float bands = texture(noise_tex, vec2(0.31, h * 0.02)).r * 0.5 + texture(noise_tex, vec2(0.73, h * 0.09)).r * 0.5;
	base *= mix(1.0, mix(0.65, 1.38, smoothstep(0.32, 0.68, bands)), strata);
	vec3 d = mix(vec3(0.50 + b * 0.65 + (a - 0.5) * 0.4), tri(rock_tex, wpos / tile, w) / max(rock_mean, vec3(0.03)), has_rock);
	base *= d;
	base = mix(base, base * vec3(1.12, 1.10, 1.04), smoothstep(0.5, 0.9, n.y));
	ALBEDO = clamp(base, vec3(0.0), vec3(1.0));
	ROUGHNESS = 0.93;
	SPECULAR = 0.3;
	vec3 bn = mix(tri_nrm(grain_nrm, wpos * 0.6, w, n, 0.9), tri_nrm(rock_nrm, wpos / tile, w, n, 1.0), has_rock_n);
	NORMAL = normalize((VIEW_MATRIX * vec4(bn, 0.0)).xyz);
}
