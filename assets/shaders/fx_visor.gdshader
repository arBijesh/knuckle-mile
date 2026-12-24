shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Opaque coated glass for visors and vehicle windows. Opaque on purpose: it sorts correctly,
// receives screen-space reflections and costs far less than real transparency.
uniform vec3 glass_color : source_color = vec3(0.012, 0.014, 0.016);
uniform vec3 coat_color : source_color = vec3(0.9, 0.55, 0.25);
uniform float coating : hint_range(0.0, 1.0) = 0.35; // mirror coating strength
uniform float iridescence : hint_range(0.0, 1.0) = 0.3;
uniform float dirt : hint_range(0.0, 1.0) = 0.1;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 op;
void vertex() { op = VERTEX; }
void fragment() {
	float nv = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	vec3 film = 0.6 + 0.4 * cos(6.283 * (vec3(0.0, 0.33, 0.67) + nv * 1.1));
	vec3 coat = mix(coat_color, coat_color * film * 1.4, iridescence);
	float grime = dirt * smoothstep(0.45, 0.9, texture(noise_tex, op.xy * 2.3 + op.z).r * 0.7 + texture(noise_tex, op.zy * 7.0).g * 0.4);
	ALBEDO = mix(mix(glass_color, coat, coating), vec3(0.32, 0.28, 0.22), grime * 0.35);
	METALLIC = coating * (1.0 - grime);
	SPECULAR = 0.6;
	ROUGHNESS = 0.03 + grime * 0.45;
}
