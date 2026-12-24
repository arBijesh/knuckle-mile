shader_type spatial;
// Scanned solids (rocks, poles, bark): tint, lichen and dust on top, wet band at the sea.
render_mode specular_schlick_ggx;
#include "res://assets/shaders/slice_common.gdshaderinc"
uniform sampler2D albedo_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D arm_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(1.0);
uniform float keep_colour = 1.0;
uniform float top_dust = 0.0;
uniform float sea_level = -1000.0;
uniform float gain = 1.0;
varying vec3 wp;
varying flat float rnd;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	rnd = fract(dot(MODEL_MATRIX[3].xz, vec2(0.137, 0.371)));
}

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	vec3 arm = texture(arm_tex, UV).rgb;
	vec3 nB = texture(noise_tex, wp.xz * 0.12 + wp.y * 0.09).rgb;
	vec3 nD = texture(noise_tex, wp.xz * 0.9 + wp.yy * 0.7).rgb;
	c = mix(vec3(dot(c, vec3(0.34, 0.45, 0.21))), c, keep_colour) * tint * gain * mix(0.80, 1.18, rnd) * mix(0.78, 1.20, nB.r);
	NORMAL_MAP = vec3(texture(normal_tex, UV).rg, 1.0);
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float top = smoothstep(0.45, 0.85, wn.y + (nD.g - 0.5) * 0.5) * top_dust;
	c = mix(c, vec3(0.27, 0.235, 0.15) * mix(0.6, 1.2, nD.r), top * smoothstep(0.40, 0.62, nB.g) * 0.75);
	float wet = 1.0 - smoothstep(0.5, 2.1, wp.y - sea_level + (nB.b - 0.5) * 1.6);
	ALBEDO = c * (1.0 - wet * 0.55);
	ROUGHNESS = mix(clamp(arm.g, 0.3, 1.0), 0.22, wet);
	AO = arm.r;
	AO_LIGHT_AFFECT = 0.4;
	SPECULAR = 0.4;
}
