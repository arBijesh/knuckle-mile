// Leaves and stems. Vertex colour: r occlusion, g per-leaf random, b sway.
#include "res://assets/shaders/road_common.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 tint_b : source_color = vec3(1.0);
uniform float cut = 0.0;
uniform float gloss = 0.62;
uniform float through = 0.5; // light passing through the leaf
uniform float sway = 0.05;
uniform float ndepth = 1.0;
uniform float clock = 0.0; // wind time from Scenery. TIME here would make the engine draw every plant in an extra pass.
varying vec3 vcol;
varying flat vec4 inst;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	inst = INSTANCE_CUSTOM;
	vcol = COLOR.rgb;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = clock;
	float gust = textureLod(noise_tex, o.xz * 0.006 + vec2(t * 0.035, t * 0.02), 2.0).r;
	float a = sin(t * 1.7 + o.x * 0.31 + o.z * 0.27) * 0.35 + (gust - 0.35) * 2.2;
	float fl = sin(t * 7.0 + COLOR.g * 40.0) * 0.18;
	vec3 off = vec3(-0.86, -0.10, 0.50) * (a + fl) * sway * COLOR.b * 1.6;
	mat3 m = mat3(MODEL_MATRIX);
	VERTEX += (off * m) / dot(m[1], m[1]); // rotation and even scale only, so no matrix inverse
}

void fragment() {
	vec4 c = texture(albedo_tex, UV);
#ifdef CUT_OUT
	vec2 sz = vec2(textureSize(albedo_tex, 0));
	vec2 dx = dFdx(UV * sz), dy = dFdy(UV * sz);
	float lod = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	ALPHA = c.a * (1.0 + lod * 0.28); // keep cover as cards shrink
	ALPHA_SCISSOR_THRESHOLD = cut;
#endif
	vec3 k = mix(tint, tint_b, clamp(inst.r + (vcol.g - 0.5) * 0.5, 0.0, 1.0));
	vec3 col = c.rgb * k * mix(0.72, 1.22, vcol.g) * mix(0.75, 1.15, inst.g);
	float ao = vcol.r;
	ALBEDO = col * mix(0.42, 1.0, ao);
	NORMAL_MAP = vec3(texture(normal_tex, UV).rg, 1.0);
	NORMAL_MAP_DEPTH = ndepth;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ROUGHNESS = mix(gloss, 0.95, 1.0 - ao);
	SPECULAR = 0.32 * ao;
	AO = ao;
	AO_LIGHT_AFFECT = 0.55;
	BACKLIGHT = col * vec3(1.05, 1.15, 0.45) * through * ao;
}
