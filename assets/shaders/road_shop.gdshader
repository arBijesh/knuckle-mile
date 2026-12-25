shader_type spatial;
// Solid parts of Ironside's shop rows and what stands outside them (scripts/road/shopfront.gd).
// UV2 = (part, shop number), COLOR = wall paint, COLOR.a = shade under covers,
// INSTANCE_CUSTOM = (road distance modulo two lamp spacings, side, seed, one digit per shop).
render_mode specular_schlick_ggx;
#include "res://assets/shaders/road_town.gdshaderinc"
uniform sampler2D sign_tex : repeat_disable, filter_linear_mipmap_anisotropic;
uniform float gap = 4.2;
varying vec3 lp;
varying vec3 ln;
varying vec3 paint;
varying float shade;
varying flat vec4 ins;
varying flat vec2 id;
varying flat vec2 kind; // (state, trade)

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	ins = INSTANCE_CUSTOM;
	id = UV2;
	kind = shop_kind(ins, id.y);
	paint = COLOR.rgb;
	shade = COLOR.a;
}

vec3 pick(float k, vec3 a, vec3 b, vec3 c, vec3 d) { return k < 0.25 ? a : (k < 0.5 ? b : (k < 0.75 ? c : d)); }

void fragment() {
	float far = -VERTEX.z, part = id.x, unit = id.y;
	vec3 n = normalize(ln);
	vec2 u = hash2(vec2(unit + 3.0, floor(ins.z * 733.0))), h = hash2(vec2(unit + 5.0, floor(ins.z * 389.0)));
	float state = kind.x, open = step(state, 7.5);
	vec3 nB = texture(noise_tex, vec2(lp.x + lp.z, lp.y) * 0.11 + ins.z).rgb;
	float drip = texture(noise_tex, vec2((lp.x + lp.z) * 0.9, lp.y * 0.05) + ins.z).g;
	vec3 wood = u.x < 0.5 ? pick(u.x * 2.0, vec3(0.012, 0.045, 0.034), vec3(0.085, 0.014, 0.012), vec3(0.012, 0.026, 0.060), vec3(0.020, 0.020, 0.021))
			: pick(u.x * 2.0 - 1.0, vec3(0.34, 0.31, 0.25), vec3(0.13, 0.070, 0.032), vec3(0.045, 0.085, 0.080), vec3(0.24, 0.12, 0.022));
	vec3 c = paint, glow = vec3(0.0), warm = vec3(1.0, 0.74, 0.45);
	float rough = 0.85, metal = 0.0, spec = 0.4;

	if (part < 0.5) { // brick, or painted render on some shops
		vec3 tone = c * mix(vec3(0.75), vec3(1.25, 1.12, 1.0), h.x);
		if (h.y < 0.72) {
			vec2 b = vec2(UV.x / 0.225, UV.y / 0.075);
			b.x += 0.5 * mod(floor(b.y), 2.0);
			vec2 e = abs(fract(b) - 0.5), w = fwidth(b), r = hash2(floor(b));
			float joint = max(smoothstep(0.465 - w.x, 0.48 + w.x, e.x), smoothstep(0.40 - w.y, 0.45 + w.y, e.y));
			float show = 1.0 - smoothstep(0.35, 0.9, w.y);
			c = mix(tone, mix(tone * mix(0.74, 1.20, r.x) * mix(vec3(1.0), vec3(0.72, 0.70, 0.78), step(0.88, r.y)), vec3(0.20, 0.185, 0.165), joint * 0.7), show);
			n = normalize(n + vec3((fract(b.x) - 0.5) * smoothstep(0.36, 0.5, e.x), (fract(b.y) - 0.5) * smoothstep(0.25, 0.5, e.y), 0.0) * 0.9 * show * step(0.5, abs(n.z)));
		} else {
			c = mix(vec3(0.42, 0.39, 0.34), tone, 0.35) * mix(0.8, 1.1, nB.g);
			c = mix(c, vec3(0.16, 0.075, 0.05), smoothstep(0.70, 0.74, nB.r) * 0.8); // render fallen away from the brick
		}
		c *= 1.0 - smoothstep(0.45, 0.75, drip) * 0.45;
	} else if (part < 1.5) {
		c = mix(vec3(0.36, 0.33, 0.28), vec3(0.22, 0.21, 0.20), h.y) * mix(0.7, 1.2, nB.r) * (1.0 - smoothstep(0.45, 0.75, drip) * 0.4);
	} else if (part < 2.5) {
		c = wood * mix(0.75, 1.2, nB.g) * (lp.y > 4.0 && u.x < 0.5 ? 1.6 : 1.0);
		c = mix(c, vec3(0.19, 0.15, 0.11), smoothstep(0.66, 0.72, texture(noise_tex, UV * 0.8 + ins.z).b) * smoothstep(0.5, 0.62, nB.b) * 0.3 * step(-0.01, lp.z)); // chipped paint
		rough = 0.42;
	} else if (part < 3.5) { // name board
		float name = kind.y * 2.0 + step(0.5, h.x);
		float small = mix(1.0, 1.35, fract(h.x * 7.0)); // not every painter wrote as large
		vec2 q = (UV - 0.5) * small + 0.5;
		float text = texture(sign_tex, vec2(q.x, (name + 1.0 - clamp(q.y, 0.03, 0.97)) / 16.0)).r;
		vec3 ink = dot(wood, vec3(0.333)) > 0.12 ? vec3(0.035, 0.03, 0.028) : mix(vec3(0.72, 0.66, 0.52), vec3(0.62, 0.40, 0.10), step(0.6, u.y));
		vec2 rim = abs(UV - 0.5) * vec2(4.86, 0.6);
		float line = smoothstep(2.355, 2.365, max(rim.x, rim.y + 2.105)) * (1.0 - smoothstep(2.375, 2.385, max(rim.x, rim.y + 2.105)));
		c = mix(wood * mix(0.8, 1.15, nB.g), ink, max(text, line));
		rough = 0.45;
		// open shops light their boards: either from the small lamps above, or the letters themselves
		float pools = 0.35 + 0.65 * pow(0.5 + 0.5 * cos((UV.x * 4.86 + 0.32 - 1.1) / 1.65 * 6.2832), 2.0);
		glow = open * (c * warm * 2.6 * pools * mix(0.5, 1.0, UV.y) + step(0.72, h.y) * text * mix(warm, vec3(0.75, 0.9, 1.0), step(0.86, h.y)) * 1.1);
	} else if (part < 4.5) { // awning
		vec3 dye = pick(h.x, vec3(0.13, 0.018, 0.015), vec3(0.014, 0.060, 0.036), vec3(0.016, 0.034, 0.085), vec3(0.17, 0.145, 0.10));
		float stripe = step(0.45, u.y) * step(0.5, fract(UV.x / 0.6109));
		c = mix(dye, vec3(0.40, 0.37, 0.31), stripe) * mix(0.65, 1.15, nB.r) * mix(1.0, 0.7, UV.y);
		rough = 0.95;
		glow = c * warm * open * (n.y < 0.0 ? 0.9 : 0.10); // light from the shop below, a little through the cloth
	} else if (part < 5.5) {
		c = mix(vec3(0.035, 0.036, 0.04), vec3(0.11, 0.05, 0.025), smoothstep(0.62, 0.72, nB.b));
		rough = 0.5; metal = 0.4;
	} else if (part < 6.5) { // tiles under the windows and in the doorway
		vec2 t = UV / vec2(0.15, 0.15), e = abs(fract(t) - 0.5), w = fwidth(t);
		float joint = smoothstep(0.44 - w.x, 0.47 + w.x, max(e.x, e.y)) * (1.0 - smoothstep(0.4, 1.0, w.x));
		float chess = mod(floor(t.x) + floor(t.y), 2.0);
		c = n.y > 0.7 ? mix(vec3(0.30, 0.28, 0.24), vec3(0.05, 0.05, 0.055), chess) : (h.y < 0.5 ? wood * 1.4 + 0.012 : mix(vec3(0.24, 0.23, 0.2), wood, 0.4));
		c = mix(c, vec3(0.10, 0.095, 0.09), joint * 0.7) * mix(0.7, 1.1, nB.r);
		rough = 0.28;
	} else if (part < 7.5) {
		c = mix(paint, vec3(0.20, 0.17, 0.15), 0.6) * mix(0.5, 1.0, nB.r) * (1.0 - smoothstep(0.45, 0.75, drip) * 0.4);
	} else if (part < 8.5) {
		c *= mix(0.75, 1.2, nB.g);
		rough = 0.6;
	} else {
		glow = warm * 9.0 * open;
		c = vec3(0.2);
	}
	float street = part > 7.5 ? 1.0 : mix(0.45, 1.0, smoothstep(0.0, 0.9, lp.y + nB.r * 0.5));
	c *= street;
	// light that falls out of the shop on the doorway, the sills and what stands in front
	float out_z = max(lp.z, 0.0);
	vec3 tone = state < 7.5 && (state == 1.0 || state == 3.0 || state == 5.0) ? vec3(0.82, 0.93, 1.0) : vec3(1.0, 0.72, 0.42);
	float face = lp.z < -0.01 ? 0.75 : clamp(0.18 - n.z * 0.8 + abs(n.x) * 0.30 + max(n.y, 0.0) * 0.35, 0.0, 1.0) / (1.0 + out_z * out_z);
	glow += c * tone * open * face * step(lp.y, 3.12) * step(part, 8.5) * (part > 6.5 && part < 7.5 ? 0.0 : 1.3);
	// COLOR.a darkens what lies under a cover, but only for light from above
	vec3 light = lamps(ins.xyz, lp, n, gap) * mix(shade, 1.0, 0.25);
	if (part < 5.5 && lp.z < 0.13) light *= 1.0 - 0.45 * exp(-abs(lp.y - 3.05) * 5.0) * step(lp.y, 3.12);
	ALBEDO = c * mix(shade, 1.0, 0.3);
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
	EMISSION = c * light + glow;
}
