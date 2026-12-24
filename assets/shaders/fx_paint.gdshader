shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://assets/shaders/fx_common.gdshaderinc"
// Two-layer vehicle paint: flaked base under clear lacquer, plus road dirt.
// instance `tint` lets a whole fleet share one material.
uniform vec3 base_color : source_color = vec3(0.45, 0.02, 0.02);
instance uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D livery_tex : source_color, hint_default_transparent, filter_linear_mipmap_anisotropic; // alpha = graphic
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D flake_tex : filter_linear_mipmap, repeat_enable;
uniform float metallic_amount : hint_range(0.0, 1.0) = 0.55;
uniform float base_roughness : hint_range(0.05, 1.0) = 0.38;
uniform float flake : hint_range(0.0, 1.0) = 0.35;
uniform float flake_scale = 9.0;
uniform float flop : hint_range(0.0, 1.0) = 0.45; // edge darkening of metallic paint
uniform float clear : hint_range(0.0, 1.0) = 1.0;
uniform float clear_roughness : hint_range(0.0, 1.0) = 0.04;
uniform float dirt : hint_range(0.0, 1.0) = 0.15;
uniform vec3 dirt_color : source_color = vec3(0.30, 0.25, 0.19);
uniform float dirt_low = 0.1;
uniform float dirt_high = 0.9;
varying vec3 op;
varying vec3 on;
void vertex() { op = VERTEX; on = NORMAL; }
void fragment() {
	vec3 n = normalize(on);
	vec3 w = fx_tri_w(n);
	vec4 liv = texture(livery_tex, UV);
	vec3 col = mix(base_color * tint.rgb, liv.rgb, liv.a);
	float d = fx_dirt(noise_tex, op, n, dirt, dirt_low, dirt_high);
	float nv = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	// Flakes fade out before they become smaller than a pixel, so they never crawl.
	float px = length(fwidth(op)) * flake_scale * 72.0;
	float fv = flake * (1.0 - smoothstep(0.35, 1.1, px)) * (1.0 - d);
	vec3 fl = fx_tri(flake_tex, op * flake_scale, w).rgb * 2.0 - 1.0;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(fl, 0.0)).xyz * fv * 0.22);
	col *= mix(1.0, mix(1.0 - 0.55 * flop, 1.12, nv * nv), metallic_amount);
	col *= 1.0 + fl.x * fv * 0.25;
	ALBEDO = mix(col, dirt_color, d * 0.85);
	METALLIC = metallic_amount * (1.0 - d);
	ROUGHNESS = mix(base_roughness, 0.88, d);
	SPECULAR = 0.5;
	CLEARCOAT = clear * (1.0 - d * 0.9);
	CLEARCOAT_ROUGHNESS = clear_roughness + 0.03 * texture(noise_tex, op.xz * 0.6 + op.yy).r + d * 0.4;
}
