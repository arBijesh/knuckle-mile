shader_type spatial;
// Solid parts of Allangadi's shops, what stands outside them and what hangs on the walls (scripts/road/shopfront.gd, bazaar.gd).
// UV2 = (part, shop number), COLOR = wall paint, COLOR.a = shade under covers,
// INSTANCE_CUSTOM = (road distance modulo two lamp spacings, side, seed, one digit per shop).
render_mode specular_schlick_ggx;
#include "res://assets/shaders/road_town.gdshaderinc"
uniform sampler2D sign_tex : source_color, repeat_disable, filter_linear_mipmap_anisotropic; // sheet of painted shop boards
uniform sampler2D sign_surf : hint_default_white, repeat_disable, filter_linear_mipmap_anisotropic;
uniform vec4 names[20]; // where a board lies on the sheet: two for each trade, then four for closed shops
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
	bool own = part > 10.5; // air conditioners, pipes, tanks, washing: not in the colour of the house
	vec3 c = own ? vec3(UV, (part - 11.0) / 0.9) : paint, glow = vec3(0.0), warm = vec3(1.0, 0.74, 0.45);
	float rough = 0.85, metal = 0.0, spec = 0.4;

	if (own) part = 8.0;
	if (part < 1.5) { // lime wash in the shop's own colour; ledges and sunshades in white or a paler shade of it
		vec3 wash = c;
		if (part < 0.5 && lp.y > 3.8 && u.y < 0.75) wash = pick(u.y / 0.75, vec3(0.58, 0.31, 0.32), vec3(0.32, 0.48, 0.38), vec3(0.28, 0.41, 0.51), vec3(0.60, 0.45, 0.20));
		if (part > 0.5) wash = mix(vec3(0.45, 0.43, 0.38), wash, h.y < 0.5 ? 0.1 : 0.6);
		c = mix(wash, mix(wash, vec3(0.60, 0.58, 0.53), 0.35), smoothstep(0.35, 0.65, nB.g)) * mix(0.75, 1.1, nB.r);
		c = mix(c, mix(wash.gbr, vec3(0.40, 0.36, 0.30), 0.6) * 0.7, smoothstep(0.68, 0.74, nB.b) * 0.7); // an older coat
		// rain has run down from the roof edges and off the ledges
		float fine = texture(noise_tex, vec2((lp.x + lp.z) * 1.4, lp.y * 0.06) - ins.z).r, where = texture(noise_tex, vec2(lp.x * 0.06, 0.3) + ins.z * 5.0).b;
		float wet = smoothstep(0.43, 0.70, drip * 0.72 + fine * 0.28 + (part > 0.5 ? 0.05 : 0.0)) * smoothstep(0.30, 0.54, where) * step(abs(n.y), 0.5);
		c = mix(c, c * 0.35 + vec3(0.018, 0.019, 0.016), wet * (lp.y > 3.8 ? 0.85 : 0.45));
	} else if (part < 2.5) {
		c = wood * mix(0.75, 1.2, nB.g) * (lp.y > 4.0 && u.x < 0.5 ? 1.6 : 1.0);
		c = mix(c, vec3(0.19, 0.15, 0.11), smoothstep(0.66, 0.72, texture(noise_tex, UV * 0.8 + ins.z).b) * smoothstep(0.5, 0.62, nB.b) * 0.3 * step(-0.01, lp.z)); // chipped paint
		rough = 0.42;
	} else if (part < 3.5) { // name board
		int name = int(kind.y) + (h.x < 0.5 ? 0 : 8);
		if (state > 7.5) name = 16 + int(mod(floor(ins.z * 97.0) + unit, 4.0));
		vec2 q = names[name].xy + names[name].zw * vec2(UV.x, 1.0 - UV.y);
		vec4 face = texture(sign_surf, q);
		c = texture(sign_tex, q).rgb;
		rough = face.z;
		// open shops light their boards: painted ones from the small lamps above, plastic ones from inside
		float pools = 0.35 + 0.65 * pow(0.5 + 0.5 * cos((UV.x * 4.86 + 0.32 - 1.1) / 1.65 * 6.2832), 2.0);
		glow = open * c * mix(warm * 0.9 * pools * mix(0.5, 1.0, UV.y), c * 1.3, face.a);
	} else if (part < 4.5) { // awning
		vec3 dye = pick(h.x, vec3(0.30, 0.030, 0.022), vec3(0.020, 0.150, 0.080), vec3(0.022, 0.085, 0.300), vec3(0.42, 0.250, 0.035));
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
		c = mix(paint, vec3(0.30, 0.28, 0.24), 0.35) * mix(0.6, 1.0, nB.r) * (1.0 - smoothstep(0.45, 0.75, drip) * 0.4);
	} else if (part < 8.5) {
		c *= mix(0.75, 1.2, nB.g);
		rough = 0.6;
	} else if (part > 9.5) { // on a stall, lit by the bulb over it
		vec3 d = vec3(0.0, UV) - lp;
		float r2 = dot(d, d);
		c *= mix(0.75, 1.2, nB.g);
		rough = 0.6;
		glow = c * warm * 1.9 * (0.30 + 0.70 * max(dot(n, d) / sqrt(r2), 0.0)) / (r2 + 0.30);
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
