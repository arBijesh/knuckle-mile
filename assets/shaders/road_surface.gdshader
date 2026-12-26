shader_type spatial;
// Worn asphalt with patches, tar, paint, water and its shoulders. UV = (metres right of centre, metres along the road).
render_mode specular_schlick_ggx;
#include "res://assets/shaders/road_common.gdshaderinc"
uniform sampler2D asp : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D asp_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grv : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grv_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float half_w = 6.0;
uniform float wear = 0.8;
uniform float wet : hint_range(0.0, 1.0) = 0.0;
uniform vec3 asphalt : source_color = vec3(0.40);
uniform vec3 shoulder_col : source_color = vec3(0.5);
uniform vec3 centre_col : source_color = vec3(0.7, 0.5, 0.1);
uniform vec3 edge_col : source_color = vec3(0.8);
uniform vec3 grv_mean = vec3(0.2);
uniform float town = 0.0; // 1 = kerb and paving slabs instead of gravel
uniform float creep = 0.0; // how far soil and dust lie over the edge of the tarmac
uniform float shop_glow = 0.0; // coloured shop fronts mirrored in a wet town road
uniform float start_s = 30.0;
uniform float finish_s = 5000.0;
uniform vec4 tails[12]; // lamps of bikes and cars: metres right, metres along, height, strength (+ red, - white)
uniform int tail_count = 0;
uniform float gleam = 1.0; // strength of lamp reflections on wet tarmac
uniform float wear_offset = 0.0; // shifts cracks, patches and stains so venues never share a pattern

// Mirror light of a small lamp at L on a wet, slightly rough surface. All in road axes: right, up, forward.
float glint(vec3 L, vec3 V, vec3 m, float a, float size) {
	float d2 = dot(L, L), d = sqrt(d2);
	vec3 l = L / d;
	vec3 h = normalize(V + l);
	float a2 = min(a + size / d, 1.0);
	a2 *= a2;
	float nh = clamp(dot(m, h), 0.0, 1.0), t = nh * nh * (a2 - 1.0) + 1.0;
	float f = 0.02 + 0.98 * pow(1.0 - clamp(dot(V, h), 0.0, 1.0), 5.0);
	return a2 / (t * t) * f / (V.y + 0.06) / (d2 + 2.0);
}

float band(float v, float c, float w, float aa) { return 1.0 - smoothstep(w - aa, w + aa, abs(v - c)); }

void fragment() {
	float x = UV.x, s = UV.y + wear_offset, ax = abs(x);
	vec2 p = vec2(x, s);
	float aax = max(fwidth(x), 0.0008), aas = max(fwidth(s), 0.0008);
	vec3 nA = texture(noise_tex, p * 0.0065).rgb;
	vec3 nB = texture(noise_tex, p * vec2(0.035, 0.024) + 0.31).rgb;
	vec3 nC = texture(noise_tex, p * 0.21).rgb;
	float streak = texture(noise_tex, vec2(x * 0.21, s * 0.0035)).r;

	vec2 uv = p * 0.30;
	vec2 dx = dFdx(uv), dy = dFdy(uv);
	vec2 px = dx / 0.30, py = dy / 0.30;
	bool close = length(VERTEX) < 40.0; // tiling and fine grain show only near by, so only near by pays for them
	vec3 nD = vec3(0.45), fine = vec3(0.135);
	vec4 a; vec3 n; float r;
	if (close) {
		vec3 w; vec2 o1, o2, o3;
		tri_grid(uv, w, o1, o2, o3);
		a = tex3(asp, uv, dx, dy, w, o1, o2, o3);
		n = unpack_n(tex3(asp_n, uv, dx, dy, w, o1, o2, o3));
		r = mix(0.80, 0.62, a.a);
		nD = textureGrad(noise_tex, p * 1.35, px * 1.35, py * 1.35).rgb;
		fine = textureGrad(asp, p * 1.37 + 0.2, px * 1.37, py * 1.37).rgb;
	} else {
		a = textureGrad(asp, uv, dx, dy);
		n = unpack_n(textureGrad(asp_n, uv, dx, dy));
		r = 0.7;
	}
	float h = a.a;
	float fl = dot(fine, vec3(0.333));

	// sun-bleached old asphalt: grey-warm, broad value changes from repairs and traffic
	vec3 col = mix(vec3(dot(a.rgb, vec3(0.333))), a.rgb, 0.35) * (asphalt / 0.135) * 0.62 * vec3(1.02, 1.0, 0.98);
	col *= mix(0.62, 1.34, clamp(fl * 3.6 - 0.12, 0.0, 1.0));
	col *= mix(0.74, 1.24, smoothstep(0.30, 0.70, nA.r)) * mix(0.86, 1.12, nB.g) * mix(0.90, 1.10, nC.b);
	float rough = clamp(r * 0.35 + 0.62, 0.0, 1.0);

	// wheel paths: polished, darker with rubber; oil drip band between them
	float lane = (fract(ax / 3.0) - 0.5) * 3.0 + (nB.r - 0.5) * 0.35;
	float path = band(abs(lane), 0.78, 0.08, 0.40);
	col *= 1.0 - path * mix(0.10, 0.34, streak);
	rough -= path * mix(0.10, 0.22, nB.b);
	float drip = band(lane, 0.0, 0.0, 0.42) * smoothstep(0.35, 0.75, nC.g * 0.6 + streak * 0.5);
	col *= 1.0 - drip * 0.34;
	rough -= drip * 0.12;

	// resurfaced rectangles with sealed joints
	float is_patch = 0.0;
	float cell = 38.0, pid = floor(s / cell);
	for (float k = 0.0; k < 2.0; k += 1.0) {
		if (hash1(pid + k * 91.7) < 0.52) continue;
		vec2 hs = vec2(1.32, 2.0 + hash1(pid + 2.9 + k) * 9.0);
		vec2 c = vec2((floor(hash1(pid + 4.1 + k) * 4.0) - 1.5) * 3.0, (pid + 0.5) * cell + (hash1(pid + 8.3 + k) - 0.5) * 14.0);
		vec2 e = abs(p - c + (nC.rg - 0.5) * 0.16) - hs;
		float d = max(e.x, e.y);
		float ins = 1.0 - smoothstep(-aax, aax, d);
		vec3 fresh = vec3(0.062, 0.060, 0.058) * mix(0.75, 1.5, clamp(fl * 3.0, 0.0, 1.0)) * mix(0.8, 1.3, hash1(pid + 6.0 + k));
		col = mix(col, fresh, ins * 0.55);
		rough = mix(rough, 0.80, ins * 0.6);
		is_patch = max(is_patch, ins);
		float seal = band(d, 0.0, 0.035 + 0.03 * nC.r, aax);
		col = mix(col, vec3(0.017), seal * 0.85);
		rough = mix(rough, 0.80, seal);
		n = mix(n, vec3(0.0, 0.0, 1.0), seal * 0.7);
	}
	// tar-filled cracks: wandering lengthwise joint lines, short thermal cracks across
	float wob = (texture(noise_tex, vec2(0.13, s * 0.011)).r - 0.5) * 2.4 + (textureLod(noise_tex, vec2(0.7, s * 0.041), 0.0).g - 0.5) * 0.30;
	float l1 = band(x + wob, 3.05, 0.020 + 0.022 * nC.g, aax) * smoothstep(0.46, 0.54, streak + (nB.b - 0.5) * 0.4);
	float l2 = band(x - wob * 0.7, -2.9, 0.018 + 0.02 * nC.r, aax) * smoothstep(0.50, 0.56, nA.b * 0.5 + nB.r * 0.5);
	float tid = floor(s / 13.0), tr = 0.0;
	if (hash1(tid) > 0.42) {
	float ty = s - (tid + 0.15 + 0.7 * hash1(tid + 0.5)) * 13.0 - (textureLod(noise_tex, vec2(x * 0.045, tid * 0.37), 0.0).r - 0.5) * 3.0 - (textureLod(noise_tex, vec2(x * 0.45, tid * 0.71), 0.0).b - 0.5) * 0.4;
	float span = step(hash1(tid + 7.0) * 9.0 - 6.0, x) * step(x, hash1(tid + 9.0) * 9.0 + 0.5);
	tr = band(ty, 0.0, 0.015 + 0.02 * nC.b, aas) * span;
	}
	float tar = clamp(l1 + l2 + tr, 0.0, 1.0) * wear;
	col = mix(col, vec3(0.020), tar * 0.88);
	rough = mix(rough, 0.88, tar);
	n = mix(n, vec3(0.0, 0.0, 1.0), tar * 0.6);
	// open hairline crazing
	if (close && nB.g > 0.55) {
	float cz = smoothstep(0.022, 0.0, abs(textureGrad(noise_tex, p * 0.31, px * 0.31, py * 0.31).g - 0.5)) * smoothstep(0.55, 0.68, nB.g) * (1.0 - is_patch);
	col *= 1.0 - cz * 0.55 * wear * (1.0 - smoothstep(0.02, 0.09, aax));
	}

	// braking rubber
	float sid = floor(s / 83.0), ss = s - (sid + 0.2) * 83.0, sl = 12.0 + hash1(sid + 2.0) * 26.0;
	if (ss > 0.0 && ss < sl && hash1(sid) >= 0.45) {
	float sx = x - (hash1(sid + 5.0) - 0.5) * 8.0 - ss * ss * 0.0009 * (hash1(sid + 7.0) - 0.5);
	float sk = (band(sx, 0.0, 0.08, 0.05 + aax) + band(sx, 1.48, 0.08, 0.05 + aax)) * step(0.45, hash1(sid)) * smoothstep(0.0, 6.0, ss) * (1.0 - smoothstep(sl * 0.7, sl, ss));
	col *= 1.0 - clamp(sk, 0.0, 1.0) * 0.42;
	}

	// paint, worn off the high stones first
	float chip = smoothstep(0.38, 0.72, h * 0.55 + nD.r * 0.40 + nB.b * 0.35 - 0.12 + path * 0.10);
	float ok = (1.0 - chip * wear) * (1.0 - tar) * (1.0 - is_patch * 0.55);
	float ds = UV.y;
	float dash = smoothstep(-aas, aas, mod(ds, 12.0)) * (1.0 - smoothstep(3.0 - aas, 3.0 + aas, mod(ds, 12.0)));
	float e_wob = (nB.r - 0.5) * 0.05;
	float white = clamp(band(ax, 3.0, 0.055, aax) * dash + band(ax + e_wob, half_w - 0.32, 0.065, aax), 0.0, 1.0) * ok;
	float yellow = band(ax, 0.125, 0.05, aax) * ok;
	float dirt = mix(0.62, 1.0, nD.g) * mix(0.72, 1.0, nC.r);
	col = mix(col, edge_col * 0.85 * dirt, white * 0.92);
	col = mix(col, centre_col * 0.85 * dirt, yellow * 0.90);
	rough = mix(rough, 0.62, max(white, yellow));

	float on_road = 1.0 - step(half_w - 0.45, ax);
	// group of white bars across the road, from the mesh: UV2 = (metres past its start, 1 beside a group)
	float bars = 0.0;
	if (UV2.y > 0.995 && UV2.x > -0.5 && UV2.x < 5.4) {
		float m = mod(UV2.x + 0.3, 0.9);
		bars = band(m, 0.45, 0.15, aas) * step(0.0, UV2.x + 0.3) * step(UV2.x + 0.3, 5.4);
		bars = mix(bars, 0.33, smoothstep(0.30, 0.80, aas)) * on_road * ok;
		col = mix(col, edge_col * 0.85 * dirt, bars * 0.92);
	}
	float line = band(ds, start_s, 0.30, aas) * on_road * ok;
	col = mix(col, edge_col * 0.85 * dirt, line);
	float chk = mod(floor(x / 0.6) + floor((ds - finish_s) / 0.6), 2.0);
	float fin = band(ds, finish_s, 1.2, aas) * on_road * ok;
	col = mix(col, mix(vec3(0.02), edge_col * 0.85, chk), fin);
	float paint = clamp(max(white, yellow) + bars + line + fin, 0.0, 1.0);

	// pavement breaks up into gravel; blown grit along the edge
	// a slow wander plus small broken bites; lengths that share no common repeat, or the edge reads as saw teeth
	float brk = half_w + 0.24;
	if (ax > half_w - 0.8 && town < 0.5)
		brk += (textureLod(noise_tex, vec2(sign(x) * 0.2, s * 0.0131), 0.0).r - 0.5) * 0.62 + (nC.r - 0.5) * 0.16 + (nD.g - 0.5) * 0.12;
	vec2 gu = p.yx * 0.55, gdx = dx.yx * 1.8333, gdy = dy.yx * 1.8333;
	vec4 g = vec4(grv_mean, 0.5); vec3 gn = vec3(0.0, 0.0, 1.0);
	if (ax > half_w - 0.4 && town < 0.5) {
		g = textureGrad(grv, gu, gdx, gdy) * 0.5 + textureGrad(grv, gu * 0.61 + 0.37, gdx * 0.61, gdy * 0.61) * 0.5;
		gn = unpack_n(textureGrad(grv_n, gu, gdx, gdy));
	}
	float to_g = height_mix(smoothstep(brk - 0.10, brk + 0.10, ax), h, g.a, 3.0);
	vec3 gcol = mix(vec3(dot(g.rgb / grv_mean, vec3(0.333))), g.rgb / grv_mean, 0.8) * shoulder_col * mix(0.72, 1.18, nB.g);
	float grit = smoothstep(half_w - 1.1 - creep * 0.9, half_w + 0.2, ax + (nB.r - 0.5) * (1.5 + creep * 1.6)) * smoothstep(0.42 - creep * 0.12, 0.66 - creep * 0.10, nD.b * 0.6 + nC.g * 0.55) * (1.0 - to_g) * (1.0 - town);
	col = mix(col, shoulder_col * mix(0.7, 1.2, nD.r), grit * (0.62 + 0.22 * creep));
	rough = mix(rough, 0.95, grit);
	// town: granite kerb, then paving slabs with stains and open joints
	float slab = 0.0;
	if (town > 0.5) {
	float sx2 = ax - half_w - 0.24;
	vec2 sl2 = vec2(sx2 / 0.9, s / 0.9 + 0.5 * mod(floor(sx2 / 0.9), 2.0));
	vec2 sf = abs(fract(sl2) - 0.5);
	float joint = smoothstep(0.482 - aas, 0.496, max(sf.x, sf.y));
	slab = hash2(floor(sl2)).x;
	vec3 pave = shoulder_col * mix(0.72, 1.12, slab) * mix(0.62, 1.2, nC.g) * mix(0.55, 1.45, clamp(fl * 3.0, 0.0, 1.0)) * (1.0 - joint * 0.7);
	pave *= 1.0 - smoothstep(0.62, 0.70, nB.r * 0.6 + nC.b * 0.42) * 0.45;
	float kerb = band(ax, half_w + 0.12, 0.12, aax);
	// kerb stones of half a metre, black and white in turn; far off they melt into one grey
	float bw = mix(smoothstep(-aas, aas, 0.25 - abs(mod(UV.y, 1.0) - 0.5)), 0.5, smoothstep(0.22, 0.55, aas));
	float worn = smoothstep(0.50, 0.72, nD.r * 0.6 + nC.b * 0.5);
	vec3 stone = mix(mix(vec3(0.022), vec3(0.62, 0.61, 0.57), bw), vec3(0.20, 0.19, 0.175), worn * 0.7) * mix(0.62, 1.05, nD.g);
	pave = mix(pave, stone * (1.0 - band(mod(UV.y + 0.25, 0.5), 0.25, 0.008, aas) * 0.6 * (1.0 - smoothstep(0.05, 0.2, aas))), kerb);
	float over = smoothstep(half_w - aax, half_w + aax, ax);
	gcol = pave;
	to_g = over;
	gn = vec3(n.xy * (1.0 - joint), 1.0);
	}
	col = mix(col, gcol, to_g);
	rough = mix(rough, mix(0.95, 0.78 - 0.2 * slab, town), to_g);
	n = normalize(mix(n, gn, to_g));
	// dark worn lip where the asphalt ends
	col *= 1.0 - band(ax, mix(brk, half_w - 0.05, town), 0.03 + town * 0.08, 0.05 + town * 0.1) * 0.45;

	// rain: everything darkens, and water stands in ruts, gutters and low patches
	float damp = 0.0, puddle = 0.0;
	if (wet > 0.0) {
	float level = nA.g * 0.45 + nB.b * 0.40 + path * 0.07 + town * band(ax, half_w - 0.2, 0.2, 0.3) * 0.14 - paint * 0.01 + (0.5 - h) * 0.05;
	level += (nC.g - 0.5) * 0.07 + (nD.b - 0.5) * 0.035;
	puddle = smoothstep(0.555, 0.625, level + wet * mix(0.12, 0.08, town)) * smoothstep(0.12, 0.45, wet) * (1.0 - to_g * (1.0 - town * 0.4));
	damp = wet * mix(0.65, 1.0, smoothstep(0.35, 0.55, level + wet * 0.1));
	col *= mix(1.0, mix(0.50, 0.40, town), max(damp, puddle));
	rough = mix(rough, rough * 0.42, damp);
	rough = mix(rough, 0.035, puddle);
	n = mix(n, vec3(0.0, 0.0, 1.0), max(puddle, damp * 0.35));
	}

	ALBEDO = clamp(col, vec3(0.0), vec3(0.8));
	ROUGHNESS = clamp(rough, 0.03, 1.0);
	SPECULAR = mix(0.24, 0.5, max(damp, puddle));
	NORMAL_MAP = vec3(n.xy * mix(0.40, 0.62, to_g) * 0.5 + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 1.0;
	AO = mix(1.0, smoothstep(0.0, 0.5, h), 0.35);
	AO_LIGHT_AFFECT = 0.4;
	EMISSION = ALBEDO * lamp_col * lamp_pool(UV) * lamp_energy;
	if (wet > 0.0 && lamp_every > 0.0 && gleam > 0.0) {
		// street lamps ahead, tail lamps and headlamps drawn out into long streaks, broken up by the stones
		vec3 T = normalize(TANGENT), U = normalize(NORMAL), F = cross(U, T);
		vec3 V = vec3(dot(VIEW, T), max(dot(VIEW, U), 0.01), dot(VIEW, F));
		float a = mix(0.14, 0.045, puddle) + (1.0 - damp) * 0.12 + to_g * 0.10;
		vec3 m = normalize(vec3(n.x * 0.10 + (nC.r - 0.5) * 0.05, 1.0, n.y * 0.10));
		float k0 = floor(UV.y / lamp_every) + 1.0, street = 0.0;
		for (float i = 0.0; i < 6.0; i += 1.0) {
			float k = k0 + i, side = mod(k, 2.0) < 0.5 ? 1.0 : -1.0;
			street += glint(vec3(side * (lamp_x - 2.0) - x, 8.1, k * lamp_every - UV.y), V, m, a, 0.30);
		}
		vec3 lit = lamp_col * lamp_energy * street * 2.8;
		if (shop_glow > 0.0) {
			// the mirrored ray meets the shop fronts 4.2 m behind the pavement edge; every front has its own light
			vec3 R = reflect(-V, normalize(m * vec3(1.6, 1.0, 1.6)));
			float side = R.x < 0.0 ? -1.0 : 1.0, d = (lamp_x + 4.2 - side * x) / max(abs(R.x), 0.04);
			float along = (UV.y + R.z * d) / 5.6 + side * 31.0, up = R.y * d, id = floor(along), e = abs(fract(along) - 0.5);
			float soft = 0.16 + d * a * 0.04;
			vec3 tint = 0.55 + 0.45 * cos(TAU * (hash1(id) + vec3(0.02, 0.36, 0.62)));
			tint = mix(vec3(1.0, 0.72, 0.38), tint, 0.45) * smoothstep(0.45, 1.0, hash1(id + 5.3)); // about half are shut or dim
			float lum = smoothstep(0.5, 0.5 - soft * 2.0, e) * smoothstep(-0.2, 0.7, up) * (1.0 - smoothstep(2.6, 4.4 + d * a, up));
			float fr = 0.02 + 0.98 * pow(1.0 - clamp(dot(V, m), 0.0, 1.0), 5.0);
			lit += tint * lum * fr * shop_glow * (1.0 - smoothstep(30.0, 90.0, d)) * (1.0 - smoothstep(half_w - 0.5, half_w + 2.5, ax));
		}
		for (int i = 0; i < tail_count; i++) {
			vec3 L = vec3(tails[i].x - x, tails[i].z, tails[i].y - UV.y);
			if (L.z > 0.1) lit += (tails[i].w > 0.0 ? vec3(1.0, 0.035, 0.015) * tails[i].w * 0.20 : vec3(1.0, 0.92, 0.80) * -tails[i].w * 3.0) * glint(L, V, m, a, 0.10);
		}
		EMISSION += lit * gleam * mix(0.35, 1.0, max(damp, puddle)) * (1.0 - to_g * 0.5);
	}
}
