shader_type spatial;
// Coastal ground: gravel verge, dry turf, stones, rock on steep faces, sand and wet rock at the waterline.
// UV.x = signed metres from the centre line (or 999 on far land).
render_mode specular_schlick_ggx;
#include "res://assets/shaders/slice_common.gdshaderinc"
uniform sampler2D t_dry : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D t_grass : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D t_stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D t_rock : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D t_sand : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D t_grv : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D n_grass : repeat_enable, filter_linear_mipmap;
uniform sampler2D n_stone : repeat_enable, filter_linear_mipmap;
uniform sampler2D n_rock : repeat_enable, filter_linear_mipmap;
uniform float sea_level = -17.0;
uniform float edge_x = 8.4;
uniform float cover = 1.0; // how much scrub the far land shows
varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

vec3 bump(vec3 n, vec3 t, vec3 b, vec3 m, float k) { return normalize(n + (t * m.x + b * m.y) * k); }

void fragment() {
	vec3 N0 = normalize(wn);
	vec2 p = wp.xz;
	float dist = length(VERTEX);
	vec3 nA = texture(noise_tex, p * 0.0031).rgb;
	vec3 nB = texture(noise_tex, p * 0.019).rgb;
	vec3 nC = texture(noise_tex, p * 0.15).rgb;
	float up = wp.y - sea_level;
	float ax = abs(UV.x);
	vec2 q = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * p;

	vec4 dry = mix(texture(t_dry, p * 0.31), texture(t_dry, q * 0.19), 0.5);
	vec4 gr = mix(texture(t_grass, p * 0.36), texture(t_grass, q * 0.23), 0.5);
	vec4 st = mix(texture(t_stone, q * 0.33), texture(t_stone, p * 0.21), 0.45);
	vec3 col = dry.rgb * vec3(0.74, 0.70, 0.48) * 0.36;
	float h = dry.a;
	// turf: brown thatch with olive where the ground holds water
	vec3 gc = mix(gr.rgb * vec3(1.25, 1.15, 1.0), vec3(dot(gr.rgb, vec3(0.5, 0.45, 0.1))) * vec3(1.9, 1.5, 0.82), smoothstep(0.35, 0.65, nB.r) * 0.75);
	float kg = height_mix(smoothstep(0.32, 0.56, nB.g * 0.55 + nC.r * 0.25 + nA.r * 0.25), h, gr.a, 2.0);
	col = mix(col, gc, kg);
	h = mix(h, gr.a, kg);
	float ks = height_mix(0.6 * smoothstep(0.55, 0.76, nB.b * 0.6 + nC.g * 0.42), h, st.a, 2.5);
	vec3 sc = mix(vec3(dot(st.rgb, vec3(0.333))), st.rgb, 0.7) * vec3(1.05, 0.96, 0.84) * 0.95;
	col = mix(col, sc, ks);
	h = mix(h, st.a, ks);
	vec3 T = normalize(cross(vec3(0.0, 0.0, 1.0), N0)), B = cross(N0, T);
	vec3 nm = mix(unpack_n(texture(n_grass, p * 0.36)), unpack_n(texture(n_stone, q * 0.33)), ks);
	vec3 N = bump(N0, T, -B, nm, 0.42 * (1.0 - smoothstep(60.0, 200.0, dist)));
	float rough = 0.95;

	// gravel shoulder running out unevenly into the turf
	float gx = edge_x + 0.55 + (texture(noise_tex, vec2(sign(UV.x) * 0.3, UV.y * 0.031)).r - 0.5) * 3.2 + (nC.b - 0.5) * 1.1;
	vec4 gv = texture(t_grv, UV.yx * 0.55) * 0.5 + texture(t_grv, UV.yx * 0.55 * 0.61 + 0.37) * 0.5;
	float kv = height_mix(1.0 - smoothstep(gx - 0.5, gx + 0.5, ax), h, gv.a, 2.5);
	col = mix(col, mix(vec3(dot(gv.rgb, vec3(0.333))), gv.rgb, 0.75) * vec3(1.04, 0.95, 0.82) * mix(0.70, 1.15, nB.g) * 0.72, kv);

	// scrub cover seen from far off: dark clumps with lit tops stand in for plants beyond the scatter
	float far = smoothstep(55.0, 190.0, dist) * cover;
	vec3 nF = texture(noise_tex, p * 0.0105 + 0.2).rgb;
	float clump = smoothstep(0.43, 0.57, nF.r * 0.45 + nB.g * 0.35 + nC.b * 0.22);
	vec3 scrub = mix(vec3(0.052, 0.058, 0.026), vec3(0.115, 0.105, 0.045), nC.r) * mix(0.8, 1.3, nB.b);
	col = mix(col, vec3(0.074, 0.066, 0.031) * mix(0.40, 1.55, nC.g) * mix(0.8, 1.2, nB.r), far * 0.88);
	col = mix(col, scrub, clump * far * smoothstep(0.8, 3.0, up));

	// rock on slopes, projected from two sides
	float steep = 1.0 - N0.y;
	vec3 aw = pow(abs(N0), vec3(4.0)); aw /= aw.x + aw.y + aw.z;
	float rs = mix(0.16, 0.045, smoothstep(60.0, 400.0, dist));
	vec4 rk = texture(t_rock, wp.zy * rs) * aw.x + texture(t_rock, wp.xy * rs) * aw.z + texture(t_rock, wp.xz * rs) * aw.y;
	vec3 rn = unpack_n(texture(n_rock, wp.zy * rs)) * aw.x + unpack_n(texture(n_rock, wp.xy * rs)) * aw.z + unpack_n(texture(n_rock, wp.xz * rs)) * aw.y;
	float kr = smoothstep(0.33, 0.58, steep + (nC.r - 0.5) * 0.20 + (nB.r - 0.5) * 0.16);
	float strata = texture(noise_tex, vec2(p.x * 0.002 + p.y * 0.002, wp.y * 0.085 + nB.r * 0.12)).g;
	vec3 rc = mix(vec3(dot(rk.rgb, vec3(0.34, 0.45, 0.21))), rk.rgb, 0.32) * vec3(1.02, 0.94, 0.84) * mix(0.45, 1.20, strata) * 0.72;
	col = mix(col, rc, kr);
	N = normalize(mix(N, bump(N0, T, -B, rn, 1.5), kr));

	// beach and tide line
	float ks2 = (1.0 - smoothstep(0.7, 2.1, up + (nB.b - 0.5) * 2.6)) * (1.0 - kr * 0.8);
	vec3 sd = texture(t_sand, p * 0.4).rgb;
	col = mix(col, mix(vec3(dot(sd, vec3(0.333))), sd, 0.65) * vec3(0.84, 0.79, 0.70) * 0.56, ks2);
	N = normalize(mix(N, N0, ks2 * 0.8));
	float wet = 1.0 - smoothstep(0.35, 1.5, up + (nC.g - 0.5) * 0.9);
	col *= 1.0 - 0.58 * wet;
	rough = mix(rough, 0.24, wet);

	ALBEDO = clamp(col * mix(0.78, 1.16, nA.g), vec3(0.0), vec3(0.75));
	ROUGHNESS = rough;
	SPECULAR = mix(mix(0.22, 0.04, smoothstep(20.0, 90.0, dist)), 0.5, wet);
	AO = mix(1.0, smoothstep(0.05, 0.55, h), 0.25 * (1.0 - far));
	AO_LIGHT_AFFECT = 0.35;
	NORMAL = normalize((VIEW_MATRIX * vec4(N, 0.0)).xyz);
}
