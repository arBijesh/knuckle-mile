shader_type spatial;
// Crown cards baked from a scanned fir. A card seen edge-on thins out, so its flat shape never shows, and the crown
// is shaded as one round body: dark by the trunk and underneath, light at the tips.
render_mode cull_disabled, specular_schlick_ggx;
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
varying vec3 shade;
varying vec3 at;
varying vec3 out_dir;

void vertex() {
	shade = COLOR.rgb;
	at = VERTEX;
	out_dir = normalize(MODEL_NORMAL_MATRIX * vec3(VERTEX.x, 0.9 + VERTEX.y * 0.05, VERTEX.z));
}

void fragment() {
	vec2 sz = vec2(textureSize(leaf_tex, 0));
	float lod = max(0.0, 0.5 * log2(max(dot(dFdx(UV * sz), dFdx(UV * sz)), dot(dFdy(UV * sz), dFdy(UV * sz)))));
	vec4 c = texture(leaf_tex, UV, -0.5); // half a step sharper: the upscaler smooths what flickers
	vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	float open = smoothstep(0.10, 0.40, abs(dot(face, VIEW)));
	ALPHA = c.a * (1.0 + lod * 0.13) * (IN_SHADOW_PASS ? 1.0 : open);
	ALPHA_SCISSOR_THRESHOLD = 0.40;
	float r = length(at.xz), up = clamp(at.y / 15.0, 0.0, 1.0);
	float ao = mix(0.40, 1.0, smoothstep(0.2, 2.2, r + up * 0.9)) * mix(0.78, 1.05, up);
	float leaf = dot(c.rgb, vec3(0.3, 0.6, 0.1));
	vec3 col = c.rgb * mix(0.70, 1.75, smoothstep(0.01, 0.10, leaf)); // needles against the gaps between them
	col = mix(col, col * vec3(1.22, 1.12, 0.72), smoothstep(1.4, 3.0, r)); // fresher growth at the tips
	ALBEDO = col * shade * tint * ao;
	AO = ao;
	AO_LIGHT_AFFECT = 0.5;
	ROUGHNESS = 0.8;
	SPECULAR = 0.2 * ao;
	BACKLIGHT = ALBEDO * vec3(0.6, 0.65, 0.25);
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = normalize(mix(n, (VIEW_MATRIX * vec4(out_dir, 0.0)).xyz, 0.75));
}
