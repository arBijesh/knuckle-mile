shader_type spatial;
// Open water: long swell plus wind chop, depth-tinted, foam on crests, along the shore and round rocks.
render_mode specular_schlick_ggx, cull_disabled, depth_draw_always;
#include "res://assets/shaders/road_common.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform float clock = 0.0; // race time, so pictures and replays match
uniform vec2 wind = vec2(-0.86, 0.50);
varying vec3 wp;
varying float crest;
varying float shore; // metres of water below the calm surface

const int WAVES = 7;
void wave(vec2 p, float t, vec2 dir, float len, float amp, float steep, inout vec3 off, inout vec3 dxs, inout float cr) {
	float k = TAU / len, f = k * dot(dir, p) - sqrt(9.81 * k) * t, a = amp;
	off += vec3(dir.x * cos(f), 0.0, dir.y * cos(f)) * a * steep + vec3(0.0, a * sin(f), 0.0);
	dxs += vec3(dir.x, 0.0, dir.y) * k * a * cos(f);
	cr += sin(f) * a;
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME;
	shore = UV2.x;
	float calm = smoothstep(0.0, 9.0, shore) * 0.85 + 0.15;
	float near = 1.0 - smoothstep(250.0, 900.0, length(w - (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz));
	vec3 off = vec3(0.0), g = vec3(0.0); float cr = 0.0;
	vec2 d = wind;
	wave(w.xz, t, normalize(d), 41.0, 0.42, 0.9, off, g, cr);
	wave(w.xz, t, normalize(d + vec2(0.3, 0.5)), 27.0, 0.27, 0.9, off, g, cr);
	wave(w.xz, t, normalize(d + vec2(-0.5, -0.6)), 17.0, 0.18, 1.0, off, g, cr);
	wave(w.xz, t, normalize(d + vec2(0.7, -0.4)), 10.5, 0.11, 1.0, off, g, cr);
	wave(w.xz, t, normalize(d + vec2(-0.2, 0.9)), 6.4, 0.065, 1.0, off, g, cr);
	off *= calm * near; g *= calm * near;
	// swell stands up into breakers over the shallows
	float bz = smoothstep(6.5, 3.0, shore) * smoothstep(0.2, 1.4, shore);
	float ph = shore * 1.05 + t * 0.62 + (textureLod(noise_tex, w.xz * 0.004, 3.0).r - 0.5) * 9.0;
	float br = pow(0.5 + 0.5 * sin(ph), 5.0);
	off.y += br * bz * 0.75;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w + off, 1.0)).xyz;
	NORMAL = normalize(vec3(-g.x, 1.0, -g.z));
	crest = cr * calm + br * bz * 1.6;
	wp = w + off;
}

vec2 chop(vec2 p, float t, float scale, vec2 v) {
	// slope from height differences of tiling noise
	vec2 u = p * scale + v * t;
	float e = 1.0 / 128.0;
	float h = texture(noise_tex, u, 1.6).r;
	return vec2(texture(noise_tex, u + vec2(e, 0.0), 1.6).r - h, texture(noise_tex, u + vec2(0.0, e), 1.6).r - h);
}

void fragment() {
	float dist = length(VERTEX);
	float t = TIME;
	vec2 p = wp.xz;
	// Ripples smaller than a pixel cannot be drawn: they fade into a rougher surface instead of white speckle.
	float grain = max(length(dFdx(p)), length(dFdy(p)));
	vec4 seen = 1.0 / (1.0 + pow(grain * vec4(0.021, 0.057, 0.17, 0.49) * 14.0, vec4(2.0)));
	vec2 sl = chop(p, t, 0.021, vec2(0.006, -0.004)) * 1.5 * seen.x + chop(p.yx, t, 0.057, vec2(-0.011, 0.007)) * 1.3 * seen.y
		+ chop(p, t, 0.17, vec2(0.03, 0.021)) * 1.1 * seen.z + chop(p.yx, t, 0.49, vec2(-0.05, 0.06)) * 0.8 * seen.w;
	float blurred = 1.0 - dot(seen, vec4(0.25));
	float gust = smoothstep(0.35, 0.7, texture(noise_tex, p * 0.0016 + t * 0.0009).r);
	vec3 n = normalize(INV_VIEW_MATRIX * vec4(NORMAL * (FRONT_FACING ? 1.0 : 1.0), 0.0)).xyz;
	n = normalize(n + vec3(sl.x, 0.0, sl.y) * mix(1.6, 3.2, gust) * mix(1.0, 0.55, smoothstep(100.0, 1500.0, dist)));

	float dz = texture(depth_tex, SCREEN_UV).r;
	vec4 up = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, dz, 1.0);
	float column = max(length(up.xyz / up.w) - dist, 0.0);
	vec3 V = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float vert = column * max(V.y, 0.06);
	if (dist > 700.0) { vert = max(shore, 4.0); }

	vec3 deep = vec3(0.003, 0.020, 0.030), shallow = vec3(0.030, 0.092, 0.082);
	vec3 col = mix(shallow, deep, 1.0 - exp(-vert * 0.24));
	col += vec3(0.010, 0.040, 0.034) * clamp(crest * 0.9, 0.0, 1.0); // light through the crests

	vec3 fa = texture(noise_tex, p * 0.031 + t * 0.004).rgb, fb = texture(noise_tex, p * 0.21 - t * 0.012).rgb, fc = texture(noise_tex, p * 0.9 + t * 0.02).rgb;
	float lace = smoothstep(0.050, 0.0, abs(fb.r - 0.5)) * 0.8 + smoothstep(0.50, 0.62, fb.g * 0.55 + fc.b * 0.45) * 0.7;
	lace = mix(lace, 0.16, 1.0 - seen.z); // far away the averaged noise would read as solid foam
	float ph = shore * 1.05 + t * 0.62 + (textureLod(noise_tex, p * 0.004, 3.0).r - 0.5) * 9.0;
	float roll = pow(0.5 + 0.5 * sin(ph - 0.5), 3.0) * smoothstep(7.0, 3.0, shore) * smoothstep(0.45, 0.60, fa.r + 0.12);
	float wash = 1.0 - smoothstep(0.10, 0.9 + 1.1 * fa.g, vert);
	float caps = smoothstep(0.55, 0.80, crest + (fa.b - 0.5) * 1.0) * smoothstep(0.50, 0.60, fa.r);
	float foam = clamp(roll * (0.35 + lace) + wash * (0.25 + lace) + caps * lace * 0.9 * (1.0 - smoothstep(150.0, 700.0, dist)), 0.0, 1.0);
	foam = max(foam, smoothstep(0.12, 0.0, vert) * 0.6);
	col = mix(col, vec3(0.70, 0.72, 0.72) * mix(0.75, 1.0, fc.g), foam * 0.9);

	ALBEDO = col;
	SPECULAR = 0.27; // water, F0 0.02
	ROUGHNESS = mix(mix(0.10, 0.34, blurred), 0.85, foam);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALPHA = clamp(smoothstep(0.0, 0.18, vert) * (0.72 + 0.28 * (1.0 - exp(-vert * 0.9))) + foam * 0.3, 0.0, 1.0);
}
