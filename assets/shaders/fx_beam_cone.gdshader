shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, cull_disabled, shadows_disabled, fog_disabled;
// Fake lit air for a lamp. UV.y runs 0 at the lamp to 1 at the far end.
uniform vec3 beam_color : source_color = vec3(1.0, 0.93, 0.82);
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
instance uniform float strength = 0.05;
varying float dist;
void vertex() { dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz); }
void fragment() {
	float edge = pow(abs(dot(normalize(NORMAL), VIEW)), 2.5);
	float fall = pow(1.0 - UV.y, 2.0) * smoothstep(0.0, 0.03, UV.y);
	float dust = mix(0.7, 1.3, texture(noise_tex, vec2(UV.x * 2.0, UV.y * 0.7 - TIME * 0.05)).r);
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	float soft = clamp((-v.z / v.w + VERTEX.z) * 0.8, 0.0, 1.0);
	ALBEDO = beam_color * strength * edge * fall * dust;
	ALPHA = soft * smoothstep(1.0, 5.0, dist);
}
