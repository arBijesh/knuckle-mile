shader_type spatial;
// Firs built from folded bough pictures (tools/modeling/plants.py). COLOR: r light reaching the bough, g random per bough, b sway.
// INSTANCE_CUSTOM: random, random, far picture, tree scale. Every tree changes to its next detail step
// on its own distance, one bough at a time: the new boughs are all there before the old ones start to go.
render_mode cull_disabled, specular_schlick_ggx;
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : filter_linear_mipmap, repeat_disable;
uniform vec2 fade_in = vec2(-2.0, -1.0); // metres from the camera for a tree of scale 1
uniform vec2 fade_out = vec2(38.0, 48.0);
uniform float fine = 1.0; // near version only: needles catch the light one by one
uniform float gain = 1.4;
uniform vec3 tint_a : source_color = vec3(1.0);
uniform vec3 tint_b : source_color = vec3(1.0);
uniform float clock = 0.0;
varying flat vec3 tint;
varying vec3 shade;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float d = distance(o.xz, CAMERA_POSITION_WORLD.xz) / clamp(INSTANCE_CUSTOM.w, 0.4, 1.2);
	float come = (d - fade_in.x) / (fade_in.y - fade_in.x) * 2.0, go = (d - fade_out.x) / (fade_out.y - fade_out.x) * 2.0 - 1.0;
	shade = COLOR.rgb;
	tint = mix(tint_a, tint_b, INSTANCE_CUSTOM.x) * mix(0.82, 1.12, INSTANCE_CUSTOM.y) * gain;
	float t = clock * 1.3 + o.x * 0.21 + o.z * 0.17;
	VERTEX.xz += vec2(0.8, 0.5) * (sin(t) * 0.6 + sin(t * 2.7 + COLOR.g * 9.0) * 0.4) * 0.05 * COLOR.b;
	if (come <= shade.g || go >= shade.g) VERTEX = vec3(0.0);
}

void fragment() {
	vec2 sz = vec2(textureSize(leaf_tex, 0));
	vec2 dx = dFdx(UV * sz), dy = dFdy(UV * sz);
	float lod = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	vec4 c = texture(leaf_tex, UV, -0.5); // half a step sharper: the upscaler smooths what flickers
	ALPHA = c.a * (1.0 + lod * 0.22); // keeps the crown closed as the picture shrinks
	ALPHA_SCISSOR_THRESHOLD = 0.40;
	vec3 col = c.rgb * (0.75 + 0.5 * shade.g) * shade.r * tint;
	ALBEDO = col;
	ROUGHNESS = 0.78;
	SPECULAR = 0.22 * shade.r;
	BACKLIGHT = col * vec3(0.75, 0.80, 0.30) * shade.r;
	if (fine > 0.5) NORMAL_MAP = vec3(texture(normal_tex, UV).rg, 1.0);
	if (!FRONT_FACING) NORMAL = -NORMAL; // the crown is shaded as one round body, whichever way a bough faces
}
