shader_type spatial;
// Grass blades as geometry, placed on the terrain by the GPU: every instance looks its ground position up in
// ground_map, so a 9 km road needs only a small pool of patches around the camera.
// INSTANCE_CUSTOM = (metres past the shoulder, metres along the patch, keep threshold, random). COLOR: r height, g random, b dead.
render_mode cull_disabled, specular_schlick_ggx, skip_vertex_transform;
#include "res://assets/shaders/road_common.gdshaderinc"
uniform sampler2D ground_map : filter_nearest, repeat_disable; // world position: 32 columns per side, a row every 4 m
uniform float map_s0 = -500.0;
uniform float sea_level = -10000.0;
uniform float density = 0.6;
uniform float patchy = 0.9;
uniform float reach = 26.0; // metres past the shoulder
uniform float tall = 1.0;
uniform float dry = 0.5;
uniform vec3 green_a : source_color = vec3(0.32, 0.36, 0.19);
uniform vec3 green_b : source_color = vec3(0.40, 0.42, 0.23);
uniform vec3 straw_a : source_color = vec3(0.56, 0.49, 0.34);
uniform vec3 straw_b : source_color = vec3(0.68, 0.61, 0.46);
uniform float bend = 0.16;
uniform float clock = 0.0; // wind time from Scenery. TIME here would make the engine draw every plant in an extra pass.
instance uniform vec2 place; // s where the patch starts, side (-1 or 1)
varying vec3 vc;
varying flat vec2 rnd;
varying float macro;

vec3 ground(int c, int r) {
	return texelFetch(ground_map, ivec2(c, clamp(r, 0, textureSize(ground_map, 0).y - 1)), 0).xyz;
}

void vertex() {
	vec4 ins = INSTANCE_CUSTOM;
	vec3 o = vec3(ins.x, 0.0, ins.y);
	float rf = (place.x + o.z - map_s0) * 0.25, cf = min(o.x, 30.99);
	int r = int(floor(rf)), c = int(max(floor(cf), 0.0)) + (place.y > 0.0 ? 32 : 0);
	float fr = fract(rf), fc = cf - max(floor(cf), 0.0); // below 0: tufts out on the gravel
	vec3 a = mix(ground(c, r), ground(c, r + 1), fr), b = mix(ground(c + 1, r), ground(c + 1, r + 1), fr);
	vec3 g = mix(a, b, fc);
	float steep = abs(b.y - a.y) / max(length((b - a).xz), 0.01);
	vec3 nA = textureLod(noise_tex, g.xz * 0.019, 0.0).rgb, nB = textureLod(noise_tex, g.xz * 0.11, 0.0).rgb;
	// the turf's edge, by the same sum as the gravel in road_ground.gdshader, so blades stand exactly where the green begins
	float lip = 0.55 + (textureLod(noise_tex, vec2(place.y * 0.3, (place.x + o.z) * 0.031), 0.0).r - 0.5) * 3.2 + (textureLod(noise_tex, g.xz * 0.15, 0.0).b - 0.5) * 1.1;
	float in_turf = o.x - lip;
	float cover = density + (nA.r - 0.5) * patchy * 1.8 + (nB.g - 0.5) * patchy * 0.9;
	cover *= (smoothstep(-0.55, 0.35, in_turf) * 0.9 + 0.1 * smoothstep(-1.6, -0.3, in_turf)) * (1.0 - smoothstep(reach * 0.8, reach, o.x)) * (1.0 - smoothstep(0.55, 1.0, steep));
	cover *= step(sea_level + 2.6, g.y);
	float keep = step(ins.z, cover);
	float size = keep * tall * mix(0.45, 1.25, smoothstep(-0.6, 3.5, in_turf)) * mix(0.70, 1.45, smoothstep(0.35, 0.70, nB.r * 0.6 + nA.g * 0.4)) * (0.75 + clamp(cover, 0.0, 1.0) * 0.4);
	rnd = vec2(ins.w, fract(ins.w * 37.7));
	vc = COLOR.rgb;
	macro = nA.r;
	float t = clock;
	float gust = textureLod(noise_tex, g.xz * 0.010 + vec2(t * 0.05, t * 0.028), 1.0).g;
	float sw = 0.35 + (gust - 0.35) * 3.0 + sin(t * 3.1 + g.x * 1.3 + g.z * 0.9 + COLOR.g * 6.0) * 0.18;
	vec3 w = g + mat3(MODEL_MATRIX) * VERTEX * size - vec3(0.0, 0.015, 0.0);
	w += vec3(-0.86, -0.25, 0.50) * sw * bend * COLOR.r * COLOR.r * keep;
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = normalize(mat3(VIEW_MATRIX) * mix(normalize(mat3(MODEL_MATRIX) * NORMAL), vec3(0.0, 1.0, 0.0), 0.62));
}

void fragment() {
	vec3 green = mix(green_a, green_b, vc.g), straw = mix(straw_a, straw_b, vc.g);
	float dead = clamp(vc.b * 0.75 + rnd.x * 0.75 + (macro - 0.5) * 1.8 - 0.68 + dry + vc.r * 0.22, 0.0, 1.0);
	vec3 col = mix(green, straw, dead) * mix(0.75, 1.2, rnd.y);
	col = mix(col, straw * 1.15, smoothstep(0.55, 1.0, vc.r) * step(0.62, fract(vc.b * 7.3 + rnd.y)) * 0.55); // some tips are in seed
	float ao = mix(0.16, 1.0, smoothstep(0.0, 0.75, vc.r));
	ALBEDO = col * mix(0.5, 1.0, ao);
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ROUGHNESS = 0.72;
	SPECULAR = 0.13 * ao; // more, and it turns white towards a low sun
	AO = ao;
	AO_LIGHT_AFFECT = 0.7;
	BACKLIGHT = col * vec3(0.95, 0.85, 0.42) * 0.75 * ao;
}
