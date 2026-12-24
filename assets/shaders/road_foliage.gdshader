shader_type spatial;
// Leaf, needle and grass cards. UV2.y = sway weight, UV2.x = depth inside the crown (0 outer, 1 inner).
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, depth_prepass_alpha;

uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float cutoff = 0.42;
uniform float translucency = 0.45;
uniform float wind = 1.0;
uniform float shade_floor = 0.42;

void vertex() {
	vec3 o = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = textureLod(noise_tex, o.xz * 0.006 + TIME * vec2(0.021, 0.013), 0.0).r;
	float t = TIME * 2.1 + o.x * 0.35 + o.z * 0.27;
	vec3 push = vec3(sin(t) * 0.35 + sin(t * 2.63) * 0.2 + gust * 1.6 - 0.5, 0.0, cos(t * 0.87) * 0.35);
	VERTEX += push * UV2.y * wind;
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec4 t = texture(leaf_tex, UV);
	// keep far cards from thinning out as mips average the alpha away
	vec2 px = UV * vec2(textureSize(leaf_tex, 0));
	float lod = max(0.0, 0.5 * log2(max(dot(dFdx(px), dFdx(px)), dot(dFdy(px), dFdy(px)))));
	ALPHA = clamp(t.a * (1.0 + lod * 0.28), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = cutoff;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(leaf_tex, 0));
	vec3 c = t.rgb * pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float inner = mix(1.0, shade_floor, UV2.x);
	ALBEDO = clamp(c * inner, vec3(0.0), vec3(1.0));
	AO = inner;
	AO_LIGHT_AFFECT = 0.5;
	BACKLIGHT = c * translucency;
	ROUGHNESS = 0.78;
	SPECULAR = 0.22;
}
