shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://assets/shaders/fx_common.gdshaderinc"
// Rubber, leather and textile: triplanar grain, scuffs on convex areas, dust, faint sheen.
uniform vec3 base_color : source_color = vec3(0.035, 0.033, 0.032);
instance uniform vec4 tint : source_color = vec4(1.0);
uniform float rough : hint_range(0.0, 1.0) = 0.55;
uniform float rough_var : hint_range(0.0, 1.0) = 0.25;
uniform float spec : hint_range(0.0, 1.0) = 0.45;
uniform float grain_scale = 5.0;
uniform float grain_depth : hint_range(0.0, 2.0) = 0.5;
uniform float crease_depth : hint_range(0.0, 2.0) = 0.0;
uniform float scuff : hint_range(0.0, 1.0) = 0.2;
uniform float sheen : hint_range(0.0, 1.0) = 0.1;
uniform float dirt : hint_range(0.0, 1.0) = 0.2;
uniform float dirt_low = 0.0;
uniform float dirt_high = 1.0;
uniform vec3 dirt_color : source_color = vec3(0.30, 0.25, 0.19);
uniform sampler2D grain_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 op;
varying vec3 on;
void vertex() { op = VERTEX; on = NORMAL; }
void fragment() {
	vec3 n = normalize(on);
	vec3 w = fx_tri_w(n);
	vec3 nn = fx_tri_normal(grain_tex, op * grain_scale, n, w, grain_depth);
	float broad = fx_tri(noise_tex, op * 1.7, w).r;
	float fine = fx_tri(noise_tex, op * 5.1, w).g;
	if (crease_depth > 0.0) {
		vec3 q = op * vec3(1.1, 3.4, 1.1);
		float e = 0.012;
		float c0 = fx_tri(noise_tex, q, w).r;
		vec3 g = vec3(fx_tri(noise_tex, q + vec3(e, 0.0, 0.0), w).r, fx_tri(noise_tex, q + vec3(0.0, e, 0.0), w).r, fx_tri(noise_tex, q + vec3(0.0, 0.0, e), w).r) - c0;
		nn = normalize(nn - (g - n * dot(g, n)) * crease_depth * 4.0);
	}
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(nn, 0.0)).xyz);
	float d = fx_dirt(noise_tex, op, n, dirt, dirt_low, dirt_high);
	float s = scuff * smoothstep(0.55, 0.8, broad * 0.6 + fine * 0.5);
	vec3 col = base_color * tint.rgb * mix(0.85, 1.15, broad);
	col = mix(col, col * 1.7 + 0.012, s);
	ALBEDO = mix(col, dirt_color, d * 0.6);
	ROUGHNESS = clamp(rough + (broad - 0.5) * rough_var + s * 0.2 + d * 0.3, 0.05, 1.0);
	SPECULAR = spec * (1.0 - d * 0.5);
	METALLIC = 0.0;
	RIM = sheen; RIM_TINT = 0.4;
}
