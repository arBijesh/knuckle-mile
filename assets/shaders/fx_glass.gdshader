shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;
// Real see-through glass (windscreens, lamp covers) seen up close. Use fx_visor for traffic.
uniform vec3 tint_color : source_color = vec3(0.10, 0.12, 0.12);
uniform float opacity : hint_range(0.0, 1.0) = 0.18;
uniform float dirt : hint_range(0.0, 1.0) = 0.1;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 op;
void vertex() { op = VERTEX; }
void fragment() {
	float nv = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float f = 0.04 + 0.96 * pow(1.0 - nv, 5.0);
	float g = dirt * smoothstep(0.4, 0.9, texture(noise_tex, op.xy * 1.7 + op.z).r);
	ALBEDO = mix(tint_color, vec3(0.35, 0.31, 0.25), g);
	ALPHA = clamp(opacity + f + g * 0.35, 0.0, 1.0);
	ROUGHNESS = 0.03 + g * 0.4;
	SPECULAR = 0.5;
}
