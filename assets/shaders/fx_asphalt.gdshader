shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://assets/shaders/fx_wet.gdshaderinc"
// World-mapped asphalt with macro variation; usable as is or as a reference for a road shader.
uniform sampler2D arh_tex : filter_linear_mipmap_anisotropic, repeat_enable; // albedo tone, roughness, height
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.36, 0.355, 0.345);
uniform float tile_m = 1.6;
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec2 uv = wp.xz / tile_m;
	vec2 uv2 = mat2(vec2(0.79, 0.61), vec2(-0.61, 0.79)) * uv * 0.37 + 0.31;
	float pick = smoothstep(0.38, 0.62, texture(noise_tex, wp.xz * 0.11).r);
	vec3 a = mix(texture(arh_tex, uv).rgb, texture(arh_tex, uv2 * 2.3).rgb, pick);
	vec3 n = mix(texture(normal_tex, uv).rgb, texture(normal_tex, uv2 * 2.3).rgb, pick);
	float macro = texture(noise_tex, wp.xz * 0.013).b * 0.7 + texture(noise_tex, wp.xz * 0.057).r * 0.3;
	vec3 alb = tint * a.r * mix(0.72, 1.28, macro);
	float ro = clamp(a.g + (macro - 0.5) * 0.12, 0.05, 1.0);
	float sp = 0.4;
	float nd = 0.9;
	fx_apply_wet(alb, ro, sp, n, nd, wp, wn, a.b, wetness, noise_tex);
	ALBEDO = alb; ROUGHNESS = ro; SPECULAR = sp; NORMAL_MAP = n; NORMAL_MAP_DEPTH = nd; METALLIC = 0.0;
}
