shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://assets/shaders/fx_common.gdshaderinc"
// Bare metal from mirror chrome to brushed alloy, with optional heat tint for exhausts.
uniform vec3 metal_color : source_color = vec3(0.77, 0.78, 0.78);
uniform float rough : hint_range(0.0, 1.0) = 0.06;
uniform float brushed : hint_range(0.0, 1.0) = 0.0;
uniform vec3 brush_axis = vec3(0.0, 0.0, 1.0); // object-space direction of the brush lines
uniform float heat : hint_range(0.0, 1.0) = 0.0;
uniform float dirt : hint_range(0.0, 1.0) = 0.12;
uniform float dirt_low = 0.0;
uniform float dirt_high = 0.7;
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 op;
varying vec3 on;
void vertex() {
	op = VERTEX; on = NORMAL;
	vec3 ax = normalize(brush_axis + vec3(0.0003, 0.0007, 0.0));
	vec3 t = ax - NORMAL * dot(ax, NORMAL);
	TANGENT = length(t) > 0.02 ? normalize(t) : normalize(cross(NORMAL, vec3(0.31, 0.95, 0.05)));
	BINORMAL = normalize(cross(NORMAL, TANGENT));
}
void fragment() {
	vec3 n = normalize(on);
	vec3 ax = normalize(brush_axis + vec3(0.0003, 0.0007, 0.0));
	float along = dot(op, ax);
	vec3 rest = op - ax * along;
	float line = texture(noise_tex, vec2(along * 0.35, (rest.x + rest.y * 1.31 + rest.z * 0.77) * 7.0)).g - 0.5;
	float smudge = texture(noise_tex, op.zy * 1.3 + op.xx).r;
	float d = fx_dirt(noise_tex, op, n, dirt, dirt_low, dirt_high);
	vec3 col = metal_color * (1.0 + line * 0.30 * brushed);
	float h = heat * smoothstep(0.2, 0.8, smudge * 0.5 + 0.35);
	col = mix(col, col * (0.55 + 0.45 * cos(vec3(0.0, 1.4, 2.9) + h * 5.0 + 0.4)), h * 0.75);
	ALBEDO = mix(col, vec3(0.20, 0.17, 0.13), d * 0.8);
	METALLIC = 1.0 - d;
	ROUGHNESS = clamp(rough + (smudge - 0.5) * 0.10 * (rough + 0.25) + line * 0.18 * brushed + d * 0.6, 0.02, 1.0);
	ANISOTROPY = 0.75 * brushed * (1.0 - d);
	SPECULAR = 0.5;
}
