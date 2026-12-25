shader_type spatial;
render_mode specular_schlick_ggx;
// Painted parts of bikes and helmets: flaked base under lacquer, the model's own maps and baked shade,
// a film of road dirt that gathers low down, and stone chips. UVs run five to the metre.
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable; // green
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D flake_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.4, 0.02, 0.02);
uniform float normal_depth = 1.0;
uniform float grime = 0.35;
uniform vec3 grime_color : source_color = vec3(0.33, 0.27, 0.20);
varying float low;

void vertex() { low = 1.0 - smoothstep(0.30, 0.95, VERTEX.y); }

void fragment() {
	vec3 broad = texture(noise_tex, UV * 0.23).rgb, fine = texture(noise_tex, UV * 1.7 + 0.3).rgb;
	float shade = COLOR.r;
	float film = grime * smoothstep(0.42, 0.95, broad.r * 0.5 + fine.g * 0.3 + low * 0.55 + (1.0 - shade) * 0.35);
	float chip = step(0.74, fine.b) * smoothstep(0.50, 0.62, broad.g) * grime;
	float nv = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float near = 1.0 - smoothstep(0.02, 0.10, fwidth(UV.x) + fwidth(UV.y)); // flakes smaller than a pixel would crawl
	float flake = (texture(flake_tex, UV * 6.0).r - 0.5) * near;
	vec3 col = tint * shade * mix(0.62, 1.10, nv * nv) * (1.0 + flake * 0.35);
	col = mix(col, vec3(0.16), chip * 0.7);
	ALBEDO = mix(col, grime_color * shade, film);
	METALLIC = 0.35 * (1.0 - film) * (1.0 - chip);
	ROUGHNESS = clamp(texture(rough_tex, UV).g + 0.06 + film * 0.7, 0.12, 1.0);
	NORMAL_MAP = texture(normal_tex, UV).xyz;
	NORMAL_MAP_DEPTH = normal_depth;
	SPECULAR = 0.5;
	CLEARCOAT = 1.0 - film * 0.9;
	CLEARCOAT_ROUGHNESS = 0.03 + film * 0.5 + broad.b * 0.05;
	AO = shade;
	AO_LIGHT_AFFECT = 0.25;
}
