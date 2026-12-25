shader_type spatial;
render_mode specular_schlick_ggx;
// Riding suit and its armour: the model's own seams and folds, pebbled grain, soft crumples, patches rubbed
// smooth or gone dry, scratches and road dust. Vertex colour carries the baked shade of folds and joints.
uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable; // green
uniform sampler2D grain_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float normal_depth = 1.0;
uniform float uv_scale = 1.0;      // 1 = the unwrapped suit, less for parts mapped by the metre
uniform float own_scale = 1.0;    // repeats of the model's maps
uniform float own_depth = 1.35;
uniform float gain = 1.0;          // 1 / mean of albedo_tex, so tint is the colour of the leather
uniform float crumple = 1.0;
uniform float scuffs = 0.3;
uniform float dust = 0.10;
uniform vec3 dust_color : source_color = vec3(0.36, 0.30, 0.23);

void fragment() {
	vec2 p = UV * uv_scale;
	vec3 broad = texture(noise_tex, p * 2.3).rgb, fine = texture(noise_tex, p * 9.0 + 0.4).rgb;
	vec2 g = texture(grain_tex, p * 7.0).xy - 0.5;
	vec2 soft = texture(grain_tex, p * vec2(1.7, 0.9) + broad.xy * 0.22).xy - 0.5; // centimetre folds, seen from the chase camera
	vec2 own = texture(normal_tex, UV * own_scale).xy - 0.5;
	float worn = smoothstep(0.40, 0.62, broad.r * 0.65 + fine.g * 0.35); // 1 = rubbed, shiny
	float pit = clamp(1.0 - dot(g, g) * 5.0, 0.0, 1.0); // slopes round the pebbles hold dirt and stay matt
	float fold = clamp(1.0 - dot(own, own) * 5.0 * own_depth - dot(soft, soft) * 3.0 * crumple, 0.35, 1.0);
	float shade = COLOR.r;
	float scratch = scuffs * smoothstep(0.60, 0.72, texture(noise_tex, p * vec2(3.0, 21.0) + broad.gb * 0.15).g) * smoothstep(0.42, 0.62, broad.b);
	vec3 base = min(texture(albedo_tex, UV).rgb * gain, vec3(1.9)) * max(tint, vec3(0.012));
	base *= mix(0.72, 1.30, worn) * mix(0.72, 1.0, pit) * fold * shade;
	base = mix(base, base * 1.6 + 0.045, scratch);
	float film = dust * smoothstep(0.38, 0.75, broad.g * 0.6 + fine.b * 0.4) * (1.0 - worn * 0.6);
	ALBEDO = mix(base, dust_color * shade, film);
	NORMAL_MAP = vec3(0.5 + own * own_depth + soft * 0.55 * crumple + g * mix(0.9, 0.5, worn) * min(1.0, own_depth), 1.0);
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = clamp(texture(rough_tex, UV).g * mix(1.10, 0.60, worn) + (1.0 - pit) * 0.12 + scratch * 0.25 + film * 0.8, 0.24, 1.0);
	SPECULAR = 0.5 * shade;
	AO = shade;
	AO_LIGHT_AFFECT = 0.35;
}
