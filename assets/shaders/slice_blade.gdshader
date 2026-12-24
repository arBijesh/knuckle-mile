shader_type spatial;
// Grass blades built as geometry. COLOR: r height 0..1, g per-blade random, b dead amount.
render_mode cull_disabled, specular_schlick_ggx;
#include "res://assets/shaders/slice_common.gdshaderinc"
uniform float bend = 0.16;
varying vec3 vc;
varying flat vec4 inst;
varying float macro;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	inst = INSTANCE_CUSTOM;
	vc = COLOR.rgb;
	float t = TIME;
	macro = textureLod(noise_tex, o.xz * 0.019, 1.0).r;
	float gust = textureLod(noise_tex, o.xz * 0.010 + vec2(t * 0.05, t * 0.028), 1.0).g;
	float a = 0.35 + (gust - 0.35) * 3.0 + sin(t * 3.1 + o.x * 1.3 + o.z * 0.9 + COLOR.g * 6.0) * 0.18;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w += vec3(-0.86, -0.25, 0.50) * a * bend * COLOR.r * COLOR.r;
	// never thinner than a pixel or so: keeps far blades from sparkling
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	NORMAL = normalize(mix(NORMAL, (inverse(MODEL_MATRIX) * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.62));
}

void fragment() {
	vec3 green = mix(vec3(0.070, 0.092, 0.026), vec3(0.120, 0.135, 0.040), vc.g);
	vec3 straw = mix(vec3(0.21, 0.165, 0.080), vec3(0.36, 0.295, 0.160), vc.g);
	float dead = clamp(vc.b * 0.75 + inst.r * 0.75 + (macro - 0.5) * 2.4 - 0.30 + vc.r * 0.22, 0.0, 1.0);
	vec3 col = mix(green, straw, dead) * mix(0.75, 1.2, inst.g);
	float ao = mix(0.16, 1.0, smoothstep(0.0, 0.75, vc.r));
	ALBEDO = col * mix(0.5, 1.0, ao);
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ROUGHNESS = 0.72;
	SPECULAR = 0.25 * ao;
	AO = ao;
	AO_LIGHT_AFFECT = 0.7;
	BACKLIGHT = col * vec3(0.95, 0.85, 0.42) * 0.75 * ao;
}
