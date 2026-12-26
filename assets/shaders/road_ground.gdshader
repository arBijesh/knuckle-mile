shader_type spatial;
// Ground for every venue: gravel verge, two mixed covers, stones, rock on steep faces, beach and tide line;
// on some roads salt crust with brine, tea rows, or small fields and salt pans.
// Photo layers are divided by their mean and laid over venue colours.
// UV = (signed metres from the centre line, or 999 on far land; metres along the road).
render_mode specular_schlick_ggx;
#include "res://assets/shaders/road_common.gdshaderinc"
uniform sampler2D t_dry : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D t_grass : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D t_stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D t_rock : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D t_sand : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D t_grv : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D n_grass : repeat_enable, filter_linear_mipmap;
uniform sampler2D n_stone : repeat_enable, filter_linear_mipmap;
uniform sampler2D n_rock : repeat_enable, filter_linear_mipmap;
uniform float sea_level = -10000.0;
uniform float edge_x = 8.4;
uniform float cover = 1.0; // how much plant cover the far land shows
uniform vec3 col_a : source_color = vec3(0.5);
uniform vec3 col_b : source_color = vec3(0.5);
uniform vec3 col_stone : source_color = vec3(0.5);
uniform vec3 col_rock : source_color = vec3(0.5);
uniform vec3 col_edge : source_color = vec3(0.5);
uniform vec3 col_beach : source_color = vec3(0.8, 0.76, 0.7);
uniform vec3 col_scrub : source_color = vec3(0.30, 0.31, 0.20);
uniform vec3 m_dry = vec3(0.2);
uniform vec3 m_grass = vec3(0.2);
uniform vec3 m_stone = vec3(0.2);
uniform vec3 m_rock = vec3(0.2);
uniform vec3 m_sand = vec3(0.2);
uniform float mix_b = 0.5; // share of the second cover
uniform float stones = 0.5; // share of open stones
uniform float strata = 0.5;
uniform float town = 0.0;
uniform float salt = 0.0; // 1 = salt flat: col_a is the crust, col_b the mud along the road
uniform float fields = 0.0; // 1 = small fields, bunds and salt pans on the land side of a coast
uniform vec3 crop : source_color = vec3(0.40, 0.50, 0.18);
uniform vec3 tea = vec3(0.0); // repeat (m), offset (m), share of it: RoadTrack.tea_amount() uses the same sum
varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

// Distance to the edge of the cell in a honeycomb of width 1.
float comb(vec2 p) {
	const vec2 R = vec2(1.0, 1.7320508);
	vec2 a = mod(p, R) - R * 0.5, b = mod(p - R * 0.5, R) - R * 0.5;
	vec2 g = abs(dot(a, a) < dot(b, b) ? a : b);
	return 0.5 - max(dot(g, R * 0.5), g.x);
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

	// rock decides first: bare walls skip every cover layer, and flat land skips the rock
	float steep = 1.0 - N0.y;
	float kr = smoothstep(0.20, 0.42, steep + (nC.r - 0.5) * 0.20 + (nB.r - 0.5) * 0.16) * (1.0 - town);
	float fine_n = 1.0 - smoothstep(60.0, 200.0, dist);
	vec2 px = dFdx(p), py = dFdy(p), qx = dFdx(q), qy = dFdy(q), gdx = dFdx(UV.yx), gdy = dFdy(UV.yx);
	float hx = dFdx(wp.y), hy = dFdy(wp.y);
	vec3 T = normalize(cross(vec3(0.0, 0.0, 1.0), N0)), B = cross(N0, T);
	vec3 col = vec3(0.0), N = N0;
	float h = 0.5, rough = 0.95;
	float grain = max(length(px), length(py)); // metres of ground under one dot of the screen
	float water = 0.0; // shallow still water that shows the sky

	if (town > 0.5) {
		vec4 cn = mix(textureGrad(t_dry, p * 0.27, px * 0.27, py * 0.27), textureGrad(t_dry, q * 0.17, qx * 0.17, qy * 0.17), 0.5);
		col = cn.rgb / m_dry * col_a * mix(0.65, 1.2, nB.g) * (1.0 - smoothstep(0.62, 0.72, nB.r * 0.6 + nC.b * 0.42) * 0.4);
	} else if (salt > 0.5) {
		// brown mud on the bank and along its foot, then white crust with raised six-sided ridges and thin brine
		vec4 dry = textureGrad(t_dry, p * 0.31, px * 0.31, py * 0.31);
		vec3 mud = mix(vec3(dot(dry.rgb / m_dry, vec3(0.333))), dry.rgb / m_dry, 0.7) * col_b * mix(0.75, 1.15, nB.g);
		float out_x = ax - edge_x - (nA.g - 0.5) * 12.0 - (nB.r - 0.5) * 9.0 - (nC.r - 0.5) * 3.0;
		float white = height_mix(smoothstep(4.0, 11.0, out_x), dry.a, 0.5, 1.6);
		vec2 wob = p + (nA.rg - 0.5) * 8.0 + (nB.rg - 0.5) * 1.4 + (nC.gb - 0.5) * 0.3; // gentle, or the cells fold into swirls
		float fine = comb(wob / 1.7) * 1.7, wide = comb(wob.yx / 7.5 + 0.3) * 7.5;
		float r1 = (1.0 - smoothstep(0.04, 0.13 + grain, fine)) * (1.0 - smoothstep(0.08, 0.40, grain));
		float r2 = (1.0 - smoothstep(0.10, 0.34 + grain, wide)) * (1.0 - smoothstep(0.25, 1.4, grain));
		vec3 crust = col_a * mix(0.74, 0.98, nC.g) * mix(vec3(1.0), vec3(0.86, 0.80, 0.72), smoothstep(0.52, 0.74, nB.b * 0.6 + nA.r * 0.42) * 0.55);
		crust = mix(crust, crust * vec3(0.90, 0.86, 0.80), smoothstep(0.50, 0.12, fine) * (1.0 - smoothstep(0.08, 0.40, grain)) * 0.7);
		crust = mix(crust, col_a * 1.14, max(r1, r2) * 0.9);
		// brine close to the bank, and wide sheets of it further out
		float near_w = smoothstep(0.585, 0.625, nB.r * 0.62 + nA.g * 0.30 + nC.b * 0.10) * smoothstep(6.0, 9.0, out_x) * (1.0 - smoothstep(16.0, 24.0, out_x));
		float far_w = smoothstep(0.56, 0.60, nA.b * 0.75 + nB.g * 0.25) * smoothstep(45.0, 90.0, out_x);
		water = max(near_w, far_w) * (1.0 - max(r1, r2) * 0.9);
		float damp = max(near_w, smoothstep(0.545, 0.60, nB.r * 0.62 + nA.g * 0.30 + nC.b * 0.10) * smoothstep(5.0, 9.0, out_x) * (1.0 - smoothstep(18.0, 28.0, out_x)));
		crust *= 1.0 - 0.30 * damp;
		col = mix(mud, crust, white);
		h = mix(dry.a, 0.5 + 0.4 * max(r1, r2), white);
		rough = mix(0.95, mix(0.80, 0.5, damp), white);
		if (fine_n > 0.0) N = bump(N0, T, -B, unpack_n(textureGrad(n_stone, q * 0.33, qx * 0.33, qy * 0.33)), mix(0.75, 0.22, white) * fine_n * (1.0 - water));
		if (ax < edge_x + 3.0) {
			float gx = edge_x + 0.55 + (textureLod(noise_tex, vec2(sign(UV.x) * 0.3, UV.y * 0.031), 0.0).r - 0.5) * 3.2 + (nC.b - 0.5) * 1.1;
			vec4 gv = textureGrad(t_grv, UV.yx * 0.55, gdx * 0.55, gdy * 0.55);
			float kv = height_mix(1.0 - smoothstep(gx - 0.5, gx + 0.5, ax), h, gv.a, 2.5);
			col = mix(col, mix(vec3(dot(gv.rgb / m_stone, vec3(0.333))), gv.rgb / m_stone, 0.8) * col_edge * mix(0.72, 1.18, nB.g), kv);
		}
	} else if (kr < 0.99) {
		vec4 dry = textureGrad(t_dry, p * 0.31, px * 0.31, py * 0.31);
		vec4 gr = textureGrad(t_grass, q * 0.23, qx * 0.23, qy * 0.23);
		if (dist < 90.0) { // a second scale breaks up tiling where it can be seen
			dry = mix(dry, textureGrad(t_dry, q * 0.19, qx * 0.19, qy * 0.19), 0.5);
			gr = mix(gr, textureGrad(t_grass, p * 0.36, px * 0.36, py * 0.36), 0.5);
		}
		col = mix(vec3(dot(dry.rgb / m_dry, vec3(0.333))), dry.rgb / m_dry, 0.8) * col_a;
		h = dry.a;
		vec3 gc = mix(vec3(dot(gr.rgb / m_grass, vec3(0.333))), gr.rgb / m_grass, 0.7) * col_b;
		float kg = height_mix(smoothstep(0.62 - mix_b * 0.5, 0.86 - mix_b * 0.5, nB.g * 0.55 + nC.r * 0.25 + nA.r * 0.25), h, gr.a, 2.0);
		col = mix(col, gc, kg);
		h = mix(h, gr.a, kg);
		vec3 nm = vec3(0.0, 0.0, 1.0);
		if (fine_n > 0.0) nm = unpack_n(textureGrad(n_grass, p * 0.36, px * 0.36, py * 0.36));
		float open = smoothstep(0.85 - stones * 0.4, 1.02 - stones * 0.4, nB.b * 0.6 + nC.g * 0.42);
		if (open > 0.0) {
			vec4 st = textureGrad(t_stone, q * 0.33, qx * 0.33, qy * 0.33);
			float ks = height_mix(open, h, st.a, 2.5);
			col = mix(col, mix(vec3(dot(st.rgb / m_stone, vec3(0.333))), st.rgb / m_stone, 0.8) * col_stone, ks);
			h = mix(h, st.a, ks);
			if (fine_n > 0.0) nm = mix(nm, unpack_n(textureGrad(n_stone, q * 0.33, qx * 0.33, qy * 0.33)), ks);
		}
		N = bump(N0, T, -B, nm, 0.75 * fine_n);

		// gravel shoulder running out unevenly into the turf
		if (ax < edge_x + 4.0) {
			float gx = edge_x + 0.55 + (textureLod(noise_tex, vec2(sign(UV.x) * 0.3, UV.y * 0.031), 0.0).r - 0.5) * 3.2 + (nC.b - 0.5) * 1.1;
			vec4 gv = textureGrad(t_grv, UV.yx * 0.55, gdx * 0.55, gdy * 0.55) * 0.5 + textureGrad(t_grv, UV.yx * 0.3355 + 0.37, gdx * 0.3355, gdy * 0.3355) * 0.5;
			float kv = height_mix(1.0 - smoothstep(gx - 0.5, gx + 0.5, ax), h, gv.a, 2.5);
			col = mix(col, mix(vec3(dot(gv.rgb / m_stone, vec3(0.333))), gv.rgb / m_stone, 0.8) * col_edge * mix(0.72, 1.18, nB.g), kv);
		}
	}

	// scrub cover seen from far off: dark clumps with lit tops stand in for plants beyond the scatter
	float far = smoothstep(55.0, 190.0, dist) * cover;
	if (far > 0.0) {
		vec3 nF = textureLod(noise_tex, p * 0.0105 + 0.2, 1.0).rgb;
		float clump = smoothstep(0.43, 0.57, nF.r * 0.45 + nB.g * 0.35 + nC.b * 0.22);
		vec3 scrub = col_scrub * mix(0.6, 1.35, nC.r) * mix(0.8, 1.3, nB.b);
		col = mix(col, col * mix(0.72, 1.18, nC.g), far * 0.75);
		col = mix(col, scrub, clump * far * smoothstep(3.0, 9.0, up) * (1.0 - smoothstep(0.35, 0.6, steep)));
	}

	// tea estate beyond the planted rows: hedges along the contour, footpaths between the plots
	if (tea.x > 0.0 && ax < 900.0) {
		float u = fract((UV.y + tea.y) / tea.x), slope = max(length(N0.xz) / max(N0.y, 0.2), 0.02);
		float kt = smoothstep(0.0, 0.06, u) * (1.0 - smoothstep(tea.z - 0.06, tea.z, u));
		kt *= smoothstep(edge_x + 34.0, edge_x + 50.0, ax + (nB.r - 0.5) * 14.0) * smoothstep(0.36, 0.42, nA.r * 0.7 + nB.g * 0.3) * (1.0 - kr);
		if (kt > 0.0) {
			float step_y = exp2(floor(log2(slope * 1.9 * mix(0.85, 1.2, nB.b)))); // rows stay 1 to 2 m apart on any slope
			float c = slope < 0.05 ? ax / 1.5 : wp.y / step_y;
			float f = abs(fract(c) - 0.5) * 2.0, seen = 1.0 - smoothstep(0.45, 1.1, fwidth(c));
			float hedge = mix(0.60, 1.0 - smoothstep(0.55, 0.92, f), seen);
			vec3 leaf = crop * mix(0.70, 1.25, nC.g) * mix(vec3(0.72, 0.85, 0.80), vec3(1.12, 1.04, 0.80), smoothstep(0.35, 0.65, nB.r));
			vec3 plot = mix(vec3(0.030, 0.036, 0.014), leaf, hedge);
			float path = 1.0 - smoothstep(0.012, 0.020 + fwidth(nA.b) * 1.5, abs(nA.b - 0.5));
			plot = mix(plot, col_edge * 0.7, path * 0.6);
			col = mix(col, plot, kt);
			N = normalize(mix(N, N0 + vec3(N0.x, 0.0, N0.z) / slope * sign(fract(c) - 0.5) * f * 0.35 * seen, kt));
			h = mix(h, 0.35 + 0.4 * hedge, kt);
		}
	}
	// flat land behind a coast: small fields between low bunds, some of them flooded or laid out as salt pans
	if (fields > 0.0 && UV.x < 0.0) {
		float kf = smoothstep(42.0, 60.0, ax + (nB.r - 0.5) * 20.0) * (1.0 - smoothstep(0.012, 0.045, steep));
		if (kf > 0.0) {
			vec2 g = mat2(vec2(0.94, 0.34), vec2(-0.34, 0.94)) * p / vec2(44.0, 27.0) + (nA.rg - 0.5) * 0.35;
			vec2 id = floor(g), e = (0.5 - abs(fract(g) - 0.5)) * vec2(44.0, 27.0);
			vec3 r = vec3(hash2(id), hash1(id.x * 3.1 + id.y * 17.7));
			vec3 f = mix(crop * mix(0.72, 1.18, r.y), vec3(0.34, 0.27, 0.12) * mix(0.8, 1.2, r.y), step(0.70, r.x)) * mix(0.80, 1.15, nC.g) * mix(0.82, 1.12, nB.b);
			float pans = step(0.55, textureLod(noise_tex, id * 0.031 + 0.17, 0.0).g), wet_f = max(step(r.z, 0.16), pans * step(r.z, 0.62));
			f = mix(f, mix(vec3(0.045, 0.055, 0.035), vec3(0.50, 0.49, 0.47), pans * step(0.45, r.z)), max(wet_f, pans));
			float bund = 1.0 - smoothstep(0.45, 0.75 + grain, min(e.x, e.y));
			f = mix(f, mix(col_edge * 0.55, col_scrub, 0.4), bund * (1.0 - smoothstep(1.5, 5.0, grain)));
			col = mix(col, f, kf);
			water = wet_f * (1.0 - bund) * step(0.98, kf) * (1.0 - pans * step(0.45, r.z));
			N = normalize(mix(N, N0, kf * 0.6));
		}
	}

	// rock on slopes, projected from the sides that matter
	if (kr > 0.0) {
		vec3 aw = pow(abs(N0), vec3(5.0)); aw /= aw.x + aw.y + aw.z;
		aw = max(aw - 0.12, 0.0); aw /= aw.x + aw.y + aw.z;
		float rs = mix(0.16, 0.045, smoothstep(60.0, 400.0, dist));
		vec3 r = vec3(0.0), rn = vec3(0.0, 0.0, 0.0);
		if (aw.x > 0.0) { vec2 u = wp.zy * rs, gx = vec2(px.y, hx) * rs, gy = vec2(py.y, hy) * rs; r += textureGrad(t_rock, u, gx, gy).rgb * aw.x; if (fine_n > 0.0) rn += unpack_n(textureGrad(n_rock, u, gx, gy)) * aw.x; }
		if (aw.z > 0.0) { vec2 u = wp.xy * rs, gx = vec2(px.x, hx) * rs, gy = vec2(py.x, hy) * rs; r += textureGrad(t_rock, u, gx, gy).rgb * aw.z; if (fine_n > 0.0) rn += unpack_n(textureGrad(n_rock, u, gx, gy)) * aw.z; }
		if (aw.y > 0.0) { vec2 u = p * rs, gx = px * rs, gy = py * rs; r += textureGrad(t_rock, u, gx, gy).rgb * aw.y; if (fine_n > 0.0) rn += unpack_n(textureGrad(n_rock, u, gx, gy)) * aw.y; }
		float layer = textureLod(noise_tex, vec2(p.x * 0.002 + p.y * 0.002, wp.y * 0.085 + nB.r * 0.12), smoothstep(80.0, 500.0, dist) * 2.0).g;
		vec3 rq = r / m_rock;
		vec3 rc = mix(vec3(dot(rq, vec3(0.34, 0.45, 0.21))), rq, 0.45) * col_rock * mix(1.0, mix(0.50, 1.45, smoothstep(0.30, 0.70, layer)), strata);
		// pale beds between the dark ones, and water stains down the face
		rc = mix(rc, rc * vec3(1.10, 1.24, 1.34), smoothstep(0.60, 0.68, layer) * strata * 0.7);
		// far walls get broad, uneven stains: the fine ones would line up into stripes there
		float broad = smoothstep(50.0, 160.0, dist), run = p.x + p.y + (nB.g - 0.5) * 14.0;
		if (broad < 1.0) rc *= 1.0 - smoothstep(0.55, 0.72, textureLod(noise_tex, vec2((p.x + p.y) * 0.17, wp.y * 0.02), smoothstep(40.0, 300.0, dist) * 3.0).b) * 0.40 * (1.0 - broad);
		if (broad > 0.0) rc *= 1.0 - smoothstep(0.46, 0.66, textureLod(noise_tex, vec2(run * 0.0083, wp.y * 0.0045), 0.0).b) * 0.34 * broad;
		col = mix(col, rc, kr);
		N = normalize(mix(N, bump(N0, T, -B, rn, 1.5 * fine_n), kr));
	}

	// beach and tide line
	float wet = 0.0;
	if (up < 6.0 && UV.x > 0.0) {
		float ks2 = (1.0 - smoothstep(1.9, 3.6, up + (nB.b - 0.5) * 2.0 + step(900.0, UV.x) * 2.0)) * (1.0 - kr * 0.8);
		vec3 sd = textureGrad(t_sand, p * 0.4, px * 0.4, py * 0.4).rgb;
		col = mix(col, mix(vec3(dot(sd / m_sand, vec3(0.333))), sd / m_sand, 0.8) * col_beach, ks2);
		N = normalize(mix(N, N0, ks2 * 0.8));
		wet = 1.0 - smoothstep(0.15, 0.85, up + (nC.g - 0.5) * 0.5);
		col *= 1.0 - 0.58 * wet;
		rough = mix(rough, 0.24, wet);
	}

	if (water > 0.0) {
		col = mix(col, col * 0.12 + vec3(0.012, 0.014, 0.014), water);
		rough = mix(rough, 0.05 + 0.10 * smoothstep(0.2, 2.0, grain), water);
		N = normalize(mix(N, vec3((nC.r - 0.5) * 0.012, 1.0, (nC.g - 0.5) * 0.012), water));
		wet = max(wet, water);
	}
	ALBEDO = clamp(col * mix(0.78, 1.16, nA.g), vec3(0.0), vec3(0.75));
	ROUGHNESS = rough;
	SPECULAR = mix(0.13, 0.5, wet); // more, and dry land turns white towards a low sun
	AO = mix(1.0, smoothstep(0.05, 0.55, h), 0.45 * (1.0 - far));
	AO_LIGHT_AFFECT = 0.35;
	EMISSION = ALBEDO * lamp_col * lamp_pool(UV) * lamp_energy * step(abs(UV.x), 500.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(N, 0.0)).xyz);
}
