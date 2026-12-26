shader_type spatial;
// Palms, tea and silver oak built from folded leaf pictures (tools/modeling/palms_tea.py).
// COLOR: r light reaching the leaf, g random per leaf, b sway. INSTANCE_CUSTOM: random, random.
render_mode cull_disabled, specular_schlick_ggx;
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : filter_linear_mipmap, repeat_disable;
uniform float fine = 1.0;  // near step only: leaflets catch the light one by one
uniform float gain = 1.0;
uniform float bend = 0.10; // metres a frond tip moves
uniform vec3 tint_a : source_color = vec3(1.0);
uniform vec3 tint_b : source_color = vec3(1.0);
uniform float shade_end = 0.0; // metres where the plant's own shadow stops being drawn: it fades out before, so nothing jumps
uniform float clock = 0.0;
varying flat vec3 tint;
varying vec3 shade;
varying flat float calm;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	shade = COLOR.rgb;
	calm = shade_end > 0.0 ? smoothstep(shade_end * 0.45, shade_end * 0.95, distance(o, CAMERA_POSITION_WORLD)) : 0.0;
	tint = mix(tint_a, tint_b, INSTANCE_CUSTOM.x) * mix(0.88, 1.14, INSTANCE_CUSTOM.y) * gain;
	float t = clock * 1.2 + o.x * 0.21 + o.z * 0.17;
	VERTEX += vec3(0.8, 0.35 * sin(t * 1.9 + COLOR.g * 17.0), 0.5) * (sin(t) * 0.6 + sin(t * 2.7 + COLOR.g * 9.0) * 0.4) * bend * COLOR.b;
}

void fragment() {
	vec2 sz = vec2(textureSize(leaf_tex, 0));
	vec2 dx = dFdx(UV * sz), dy = dFdy(UV * sz);
	float lod = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	vec4 c = texture(leaf_tex, UV, -0.5); // half a step sharper: the upscaler smooths what flickers
	ALPHA = c.a * (1.0 + lod * 0.22);     // keeps the crown closed as the picture shrinks
	ALPHA_SCISSOR_THRESHOLD = 0.40;
	vec3 col = c.rgb * (0.78 + 0.44 * shade.g) * shade.r * tint;
	ALBEDO = col;
	ROUGHNESS = 0.62;
	SPECULAR = 0.22 * shade.r;
	BACKLIGHT = col * vec3(0.75, 0.80, 0.30);
	if (fine > 0.5) NORMAL_MAP = vec3(texture(normal_tex, UV).rg, 1.0);
	if (!FRONT_FACING) NORMAL = -NORMAL;  // the crown is shaded as one round body, whichever way a leaf faces
}

void light() { // the engine's own leaf light, with the sun's shadow easing off towards shade_end
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float a = LIGHT_IS_DIRECTIONAL ? mix(ATTENUATION, 1.0, calm) : ATTENUATION;
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * a * (vec3(nl) + (1.0 - nl) * BACKLIGHT);
	float nh = clamp(dot(NORMAL, normalize(VIEW + LIGHT)), 0.0, 1.0);
	SPECULAR_LIGHT += LIGHT_COLOR / PI * a * nl * pow(nh, 12.0) * 0.045 * SPECULAR_AMOUNT;
}
