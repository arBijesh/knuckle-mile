shader_type spatial;
render_mode specular_schlick_ggx;
// Riding suit: the model's own seams and folds, plus pebbled grain and patches rubbed smooth or gone dry.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D rough_tex : filter_linear_mipmap_anisotropic; // green
uniform sampler2D grain_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float normal_depth = 1.0;

void fragment() {
	vec2 g = texture(grain_tex, UV * 7.0).xy - 0.5;
	vec3 broad = texture(noise_tex, UV * 2.3).rgb, fine = texture(noise_tex, UV * 9.0 + 0.4).rgb;
	float worn = smoothstep(0.40, 0.62, broad.r * 0.65 + fine.g * 0.35); // 1 = rubbed, shiny
	float pit = clamp(1.0 - dot(g, g) * 5.0, 0.0, 1.0); // slopes round the pebbles hold dirt and stay matt
	vec3 base = texture(albedo_tex, UV).rgb * tint;
	ALBEDO = base * mix(0.75, 1.35, worn) * mix(0.72, 1.0, pit) + 0.007 * smoothstep(0.50, 0.68, fine.b) * (1.0 - worn);
	NORMAL_MAP = vec3(texture(normal_tex, UV).xy + g * mix(1.0, 0.55, worn), 1.0);
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = clamp(texture(rough_tex, UV).g * mix(1.10, 0.62, worn) + (1.0 - pit) * 0.12, 0.25, 1.0);
	SPECULAR = 0.5;
}
