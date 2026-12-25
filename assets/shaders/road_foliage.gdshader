shader_type spatial;
// Whole firs as one upright picture that turns to the camera, for the distance; with upright = 0 as two crossed pictures
// that only cast shadows. INSTANCE_CUSTOM as in road_fir.gdshader. Must light and colour a tree exactly as that shader does.
render_mode cull_disabled, specular_schlick_ggx, skip_vertex_transform;
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : filter_linear_mipmap, repeat_disable;
uniform vec2 fade_in = vec2(100.0, 122.0);
uniform float upright = 1.0;
uniform float cells = 10.0; // two pictures a kind of tree
uniform float gain = 1.4;
uniform vec3 tint_a : source_color = vec3(1.0);
uniform vec3 tint_b : source_color = vec3(1.0);
varying flat float fade;
varying flat vec3 tint;
varying flat mat3 card;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 to = CAMERA_POSITION_WORLD.xz - o.xz;
	fade = 1.0;
	if (upright > 0.5) {
		fade = clamp((length(to) / clamp(INSTANCE_CUSTOM.w, 0.4, 1.2) - fade_in.x) / (fade_in.y - fade_in.x) * 2.0, 0.0, 1.0);
		vec2 f = to / max(length(to), 0.01);
		vec3 x = vec3(f.y, 0.0, -f.x);
		w = o + x * VERTEX.x * length(MODEL_MATRIX[0].xyz) + MODEL_MATRIX[1].xyz * VERTEX.y;
		if (fade <= 0.0) w = o;
		card = mat3(VIEW_MATRIX) * mat3(x, vec3(0.0, 1.0, 0.0), vec3(f.x, 0.0, f.y));
	}
	float side = fract(INSTANCE_CUSTOM.y * 7.0) < 0.5 ? 0.0 : 1.0, turned = fract(INSTANCE_CUSTOM.x * 13.0) < 0.5 ? -1.0 : 1.0;
	card[0] *= turned;
	UV = vec2((INSTANCE_CUSTOM.z * 2.0 + side + 0.5 + (UV.x - 0.5) * turned * 0.985) / cells, UV.y);
	tint = mix(tint_a, tint_b, INSTANCE_CUSTOM.x) * mix(0.82, 1.12, INSTANCE_CUSTOM.y) * gain;
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = card[2];
}

void fragment() {
	vec2 sz = vec2(textureSize(leaf_tex, 0));
	vec2 dx = dFdx(UV * sz), dy = dFdy(UV * sz);
	float lod = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	vec4 c = texture(leaf_tex, UV);
	ALPHA = c.a * (1.0 + lod * 0.22);
	ALPHA_SCISSOR_THRESHOLD = mix(1.0, 0.40, fade); // grows from the solid middle while the mesh is still there
	vec3 col = c.rgb * tint;
	ALBEDO = col;
	ROUGHNESS = 0.78;
	SPECULAR = 0.12;
	BACKLIGHT = col * vec3(0.75, 0.80, 0.30) * 0.7;
	vec2 n = texture(normal_tex, UV).rg * 2.0 - 1.0;
	NORMAL = normalize(card * vec3(n, sqrt(max(1.0 - dot(n, n), 0.0))));
}
