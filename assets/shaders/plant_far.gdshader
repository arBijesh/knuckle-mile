shader_type spatial;
// A whole palm or oak as one upright picture that turns to the camera. Four pictures (0, 45, 90, 135 degrees) and their
// mirror images give eight sides, so a leaning palm keeps leaning the right way. Must colour a plant as plant_card does.
render_mode cull_disabled, specular_schlick_ggx, skip_vertex_transform;
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : filter_linear_mipmap, repeat_disable;
uniform float gain = 1.0;
uniform vec3 tint_a : source_color = vec3(1.0);
uniform vec3 tint_b : source_color = vec3(1.0);
varying flat vec3 tint;
varying flat mat3 card;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec2 f = CAMERA_POSITION_WORLD.xz - o.xz;
	f /= max(length(f), 0.01);
	vec3 local = transpose(mat3(MODEL_MATRIX)) * vec3(f.x, 0.0, f.y); // which side of the plant faces the camera
	int q = int(round(atan(local.x, local.z) / (PI * 0.25)) + 8.0) % 8;
	float turned = q > 3 ? -1.0 : 1.0;
	int v = q % 4;
	vec3 x = vec3(f.y, 0.0, -f.x);
	vec3 w = o + x * (VERTEX.x + CUSTOM0[v]) * turned * length(MODEL_MATRIX[0].xyz) + MODEL_MATRIX[1].xyz * VERTEX.y;
	card = mat3(VIEW_MATRIX) * mat3(x * turned, vec3(0.0, 1.0, 0.0), vec3(f.x, 0.0, f.y));
	UV = vec2((float(v) + 0.5 + (UV.x - 0.5) * 0.99) / 4.0, (UV2.x + 0.005 + UV.y * 0.995) / UV2.y);
	tint = mix(tint_a, tint_b, INSTANCE_CUSTOM.x) * mix(0.88, 1.14, INSTANCE_CUSTOM.y) * gain;
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = card[2];
}

void fragment() {
	vec2 sz = vec2(textureSize(leaf_tex, 0));
	vec2 dx = dFdx(UV * sz), dy = dFdy(UV * sz);
	float lod = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	vec4 c = texture(leaf_tex, UV);
	ALPHA = c.a * (1.0 + lod * 0.22);
	ALPHA_SCISSOR_THRESHOLD = 0.40;
	vec3 col = c.rgb * tint;
	ALBEDO = col;
	ROUGHNESS = 0.7;
	SPECULAR = 0.15;
	BACKLIGHT = col * vec3(0.75, 0.80, 0.30);
	vec2 n = texture(normal_tex, UV).rg * 2.0 - 1.0;
	NORMAL = normalize(card * vec3(n, sqrt(max(1.0 - dot(n, n), 0.0))));
}
