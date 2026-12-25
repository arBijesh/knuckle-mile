shader_type spatial;
// Whole trees as crossed pictures, for the distance. Shaded as a round crown like the near ones.
render_mode cull_disabled, specular_schlick_ggx;
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float cutoff = 0.42;
uniform float translucency = 0.45;

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec4 t = texture(leaf_tex, UV);
	// keep far cards from thinning out as mips average the alpha away
	vec2 px = UV * vec2(textureSize(leaf_tex, 0));
	float lod = max(0.0, 0.5 * log2(max(dot(dFdx(px), dFdx(px)), dot(dFdy(px), dFdy(px)))));
	ALPHA = clamp(t.a * (1.0 + lod * 0.22), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = cutoff;
	float up = 1.0 - UV.y;
	float ao = mix(0.45, 1.0, smoothstep(0.0, 0.13, abs(UV.x - 0.5) + max(up - 0.6, 0.0) * 0.25)) * mix(0.62, 1.05, smoothstep(0.25, 0.95, up));
	ao = mix(1.0, ao, smoothstep(0.24, 0.34, up)); // bare trunk below the crown
	vec3 c = t.rgb * pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	ALBEDO = clamp(c * ao * 1.12, vec3(0.0), vec3(1.0));
	AO = ao;
	AO_LIGHT_AFFECT = 0.5;
	BACKLIGHT = c * translucency;
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
}
