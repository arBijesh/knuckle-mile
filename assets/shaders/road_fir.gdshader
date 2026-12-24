shader_type spatial;
// Crown cards baked from a scanned fir. A card seen edge-on thins out, so its flat shape never shows.
render_mode cull_disabled, specular_schlick_ggx;
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
varying vec3 shade;

void vertex() {
	shade = COLOR.rgb;
}

void fragment() {
	vec4 c = texture(leaf_tex, UV);
	vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	float open = smoothstep(0.06, 0.34, abs(dot(face, VIEW)));
	vec2 sz = vec2(textureSize(leaf_tex, 0));
	float lod = max(0.0, 0.5 * log2(max(dot(dFdx(UV * sz), dFdx(UV * sz)), dot(dFdy(UV * sz), dFdy(UV * sz)))));
	ALPHA = c.a * (1.0 + lod * 0.22) * (IN_SHADOW_PASS ? 1.0 : open);
	ALPHA_SCISSOR_THRESHOLD = 0.36;
	ALBEDO = c.rgb * shade * tint;
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
	BACKLIGHT = ALBEDO * vec3(0.5, 0.55, 0.25);
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
