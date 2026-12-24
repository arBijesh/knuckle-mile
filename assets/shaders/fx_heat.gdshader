shader_type spatial;
render_mode blend_mix, depth_draw_never, unshaded, cull_disabled, shadows_disabled, skip_vertex_transform;
// Local shimmer behind an exhaust. Local use only: far road haze lives in the compositor pass.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
instance uniform float strength = 1.0;
void vertex() {
	vec3 vp = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz + vec3(VERTEX.xy, 0.0) * length(MODEL_MATRIX[0].xyz);
	POSITION = PROJECTION_MATRIX * vec4(vp, 1.0);
	VERTEX = vp;
}
void fragment() {
	vec2 n = vec2(texture(noise_tex, UV * 0.5 + vec2(0.0, TIME * 0.55)).r, texture(noise_tex, UV * 0.6 + vec2(0.4, TIME * 0.7)).r) - 0.5;
	float m = smoothstep(1.0, 0.2, length(UV * 2.0 - 1.0));
	ALBEDO = textureLod(screen_tex, SCREEN_UV + n * 0.018 * strength * m / max(-VERTEX.z * 0.4, 0.6), 0.0).rgb;
	ALPHA = m;
}
