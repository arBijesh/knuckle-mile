shader_type spatial;
// Street buildings at night. Light from every street lamp is computed on the wall, so long streets stay lit
// without real lights. INSTANCE_CUSTOM = (road distance modulo two lamp spacings, side, seed, unused).
// Local +Z faces the road; glass shows rooms with real depth, lit or dark.
render_mode specular_schlick_ggx;
#include "res://assets/shaders/road_common.gdshaderinc"
uniform sampler2D albedo_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D normal_tex : repeat_enable, filter_linear_mipmap_anisotropic, hint_normal;
uniform sampler2D rough_tex : repeat_enable, filter_linear_mipmap, hint_default_white;
uniform vec3 base : source_color = vec3(1.0);
uniform float tinted = 0.0; // 1 = takes the building's own paint colour, and brick on some buildings
uniform float glass = 0.0;
uniform float shop = 0.0; // 1 = the row of three shops: panes, awnings and fronts are found by colour
uniform float front = 6.0; // metres from the origin to the front wall
uniform float gap = 4.0; // metres from the pavement edge to the front wall
uniform float lit = 0.46;
varying vec3 lp;
varying vec3 ln;
varying vec3 lv; // from the camera to the surface, in the building's own axes
varying vec3 ahead; // the way the front wall faces, in view space
varying flat vec3 ins;
varying flat vec3 paint;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	ins = INSTANCE_CUSTOM.rgb;
	ahead = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz;
	paint = COLOR.rgb;
	lv = ((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD) * mat3(MODEL_MATRIX);
}

// 1 inside the rectangle r = (left, right, bottom, top).
float hole(vec2 p, vec4 r, vec2 aa) {
	vec2 lo = smoothstep(r.xz - aa * 0.5, r.xz + aa * 0.5, p), hi = smoothstep(r.yw - aa * 0.5, r.yw + aa * 0.5, p);
	return lo.x * lo.y * (1.0 - hi.x) * (1.0 - hi.y);
}

vec3 lamps(vec3 p, vec3 n) {
	if (lamp_every <= 0.0) return vec3(0.0);
	float along = ins.x - ins.y * p.x, k0 = floor(along / lamp_every), sum = 0.0;
	for (float i = 0.0; i <= 1.0; i += 1.0) { // the lamps before and after this spot; others are too far to matter
		float k = k0 + i, side = mod(k, 2.0) < 0.5 ? 1.0 : -1.0;
		float across = front + gap + (side == ins.y ? 2.2 : 2.0 * lamp_x - 2.2);
		vec3 d = vec3(-ins.y * (k * lamp_every - along), 7.9 - p.y, across - p.z);
		float r2 = dot(d, d);
		// lamp heads throw little light upwards
		sum += max(dot(n, d) / sqrt(r2), 0.0) / (r2 + 6.0) * smoothstep(-5.0, 2.0, d.y);
	}
	return lamp_col * sum * 17.0 * lamp_energy;
}

// Looks through the pane into a box: at = metres from the lower left corner, size = width, height, depth.
// goods 0 = home with furniture, 1 = shop with stocked shelves.
vec3 room(vec2 at, vec3 size, vec3 v, vec2 h, float goods) {
	v = normalize(v);
	v = vec3(abs(v.x) < 0.001 ? 0.001 : v.x, abs(v.y) < 0.001 ? 0.001 : v.y, max(v.z, 0.05));
	vec3 t = vec3(((v.x > 0.0 ? size.x : 0.0) - at.x) / v.x, ((v.y > 0.0 ? size.y : 0.0) - at.y) / v.y, size.z / v.z);
	float near = min(t.x, min(t.y, t.z));
	vec3 p = vec3(at, 0.0) + v * near;
	vec3 wall = mix(vec3(0.62, 0.55, 0.45), vec3(0.50, 0.56, 0.58), h.x);
	vec3 c;
	if (near == t.y) {
		c = v.y > 0.0 ? vec3(0.85) + 2.2 * smoothstep(0.55, 0.15, length((p.xz - size.xz * 0.5) * vec2(0.6, 1.0))) : vec3(0.20, 0.15, 0.11);
	} else {
		vec2 q = near == t.x ? p.zy : p.xy;
		c = wall * mix(0.55, 1.0, p.y / size.y);
		if (goods > 0.5) {
			vec2 s = vec2(q.x / 0.13, q.y / 0.38), id = floor(s), f = fract(s);
			vec2 r = hash2(id + h * 91.0);
			vec3 box = mix(vec3(0.42, 0.36, 0.28), pow(vec3(r.x, r.y, fract(r.x * 7.3 + r.y)), vec3(1.3)), 0.24) * mix(0.22, 0.75, r.y);
			c = p.y < 2.2 ? mix(vec3(0.10, 0.08, 0.06), box, step(f.y, 0.45 + 0.4 * r.x) * step(0.10, f.y) * step(0.06, f.x)) : c;
		} else {
			float it = hash1(floor(q.x / 0.9) + h.y * 57.0);
			c = mix(c, vec3(0.10, 0.075, 0.06) * (0.6 + it), step(p.y, 0.6 + 1.2 * it) * step(0.4, it));
			c = mix(c, vec3(0.30, 0.22, 0.20), step(abs(q.x - size.x * 0.5), 0.35) * step(abs(p.y - 1.7), 0.25) * step(h.x, 0.6));
		}
	}
	return c * mix(1.15, 0.55, p.z / size.z);
}

void fragment() {
	float far = -VERTEX.z;
	vec3 nB = texture(noise_tex, vec2(lp.x + lp.z, lp.y) * 0.06 + ins.z).rgb;
	vec3 nC = texture(noise_tex, vec2((lp.x + lp.z) * 0.5, lp.y * 0.05) + ins.z).rgb;
	vec3 tex = texture(albedo_tex, UV).rgb, c = tex * base, nt = vec3(0.5, 0.5, 1.0);
	float grey = dot(c, vec3(0.333));
	c = mix(c, vec3(grey) * paint * 1.7, tinted * 0.88);
	float rough = 0.8, pane = glass, unit = 0.0;
	vec3 n = normalize(ln);
	bool side = abs(n.x) > abs(n.z);
	float along = side ? lp.z : lp.x;
	vec3 into = side ? vec3(lv.z, lv.y, -sign(n.x) * lv.x) : vec3(lv.x, lv.y, -sign(n.z) * lv.z);

	if (tinted > 0.8 && fract(ins.z * 5.3) > 0.45 && far < 70.0) { // brick, with every other course shifted
		vec2 b = vec2(along / 0.23, lp.y / 0.076);
		b.x += 0.5 * mod(floor(b.y), 2.0);
		vec2 e = abs(fract(b) - 0.5), w = fwidth(b);
		float joint = max(smoothstep(0.46 - w.x, 0.47 + w.x, e.x), smoothstep(0.41 - w.y, 0.44 + w.y, e.y));
		float show = 1.0 - smoothstep(0.35, 0.9, w.y);
		c = mix(c, c * mix(0.62, 1.30, hash2(floor(b)).x) * (1.0 - joint * 0.45), show);
	}
	if (shop > 0.5) {
		unit = clamp(floor((lp.x + 8.27) / 5.52), 0.0, 2.0);
		vec2 u = hash2(vec2(unit + 3.0, floor(ins.z * 733.0)));
		float top = max(tex.r, max(tex.g, tex.b)), sat = (top - min(tex.r, min(tex.g, tex.b))) / max(top, 0.001);
		float cloth = smoothstep(0.72, 0.84, sat) * smoothstep(0.10, 0.2, top);
		vec3 dye = u.x < 0.25 ? vec3(0.055, 0.012, 0.012) : (u.x < 0.5 ? vec3(0.010, 0.030, 0.020) : (u.x < 0.75 ? vec3(0.012, 0.018, 0.040) : vec3(0.13, 0.115, 0.09)));
		dye *= 1.0 + step(0.5, u.y) * step(0.5, fract(lp.x / 0.62)) * step(2.4, lp.y) * 1.6;
		c = mix(c, dye * mix(0.7, 1.3, nB.r), cloth);
		c = mix(c, vec3(dot(c, vec3(0.333))) * paint * 1.7, 0.45 * (1.0 - cloth)) * mix(1.0, 0.72, step(unit, 1.5) * step(0.5, unit)); // no two rows look alike
		// the model has its panes only as blurred grey paint, so they are cut here with clean edges and frames
		vec4 door = unit < 0.5 ? vec4(-7.50, -6.80, 0.36, 2.06) : (unit < 1.5 ? vec4(-0.42, 0.42, 0.30, 2.08) : vec4(3.14, 3.76, 0.36, 2.06));
		vec4 bay = unit < 0.5 ? vec4(-6.30, -3.98, 0.80, 3.15) : (unit < 1.5 ? (lp.x < 0.0 ? vec4(-2.20, -1.12, 0.82, 3.15) : vec4(1.10, 2.20, 0.82, 3.15)) : vec4(4.40, 7.45, 0.82, 3.15));
		float mid = unit < 0.5 ? -5.48 : (unit < 1.5 ? 0.02 : 5.42);
		float wx = lp.x < mid ? mid - 1.20 : mid + 1.20;
		vec4 up = vec4(wx - 0.40, wx + 0.40, 5.20, 6.72);
		vec2 aa = fwidth(lp.xy);
		float here = step(0.45, n.z) * (1.0 - cloth);
		float cut = max(max(hole(lp.xy, door, aa), hole(lp.xy, bay, aa)), hole(lp.xy, up, aa)) * here;
		float rim = max(max(hole(lp.xy, door + vec4(-0.07, 0.07, -0.07, 0.07), aa), hole(lp.xy, bay + vec4(-0.07, 0.07, -0.07, 0.07), aa)), hole(lp.xy, up + vec4(-0.06, 0.06, -0.06, 0.06), aa)) * here;
		float bar = lp.y > 4.0 ? 1.0 - smoothstep(0.025, 0.025 + aa.y, abs(lp.y - 5.96))
				: (unit > 1.5 ? 1.0 - smoothstep(0.03, 0.03 + aa.x, abs(fract((lp.x - 4.40) / 1.0167 + 0.5) - 0.5) * 1.0167) : 0.0);
		pane = cut * (1.0 - bar);
		c = mix(c, lp.y > 4.0 ? vec3(0.30, 0.29, 0.27) : dye + 0.012, rim * (1.0 - pane));
	}
	c *= mix(0.72, 1.15, nB.r) * (1.0 - smoothstep(0.50, 0.85, nC.g) * 0.25) * mix(0.50, 1.0, smoothstep(0.0, 1.6, lp.y));
	if (far < 45.0) rough = clamp(textureGrad(rough_tex, UV, dFdx(UV), dFdy(UV)).g, 0.35, 1.0);

	vec3 glow = vec3(0.0);
	if (pane > 0.01) {
		vec3 g;
		if (shop > 0.5 && lp.y < 3.4) {
			vec2 h = hash2(vec2(unit, floor(ins.z * 911.0)));
			float open = step(0.35, h.x);
			vec3 light = mix(vec3(1.0, 0.74, 0.45), vec3(0.80, 0.93, 1.0), step(0.55, h.y));
			g = open * light * room(vec2(lp.x + 8.27 - unit * 5.52, lp.y), vec3(5.52, 3.2, 3.6), into, h, 1.0) * 0.85;
		} else {
			vec2 at = vec2(along + 60.0, lp.y - 0.75) / 3.0;
			vec2 cell = floor(at), f = fract(at);
			float who = floor(ins.z * 911.0) + (side ? 31.0 : 0.0);
			vec2 h = hash2(cell + who), h2 = hash2(cell.yx + floor(ins.z * 377.0) + 7.0);
			float on = step(1.0 - lit * mix(0.35, 1.25, fract(ins.z * 17.0)), h.x);
			vec3 light = mix(vec3(1.0, 0.52, 0.22), vec3(1.0, 0.80, 0.56), h.y);
			light = mix(light, vec3(0.62, 0.80, 1.0), step(0.86, h2.x));
			g = light * on * mix(0.25, 1.35, h2.y * h2.y) * room(f * 3.0, vec3(3.0, 3.0, 3.4), into, h, 0.0);
			// blinds or curtains in about half of the rooms, glowing where the lamp stands behind them
			float drawn = step(0.48, h2.x) * (h2.y > 0.55 ? step(1.0 - fract(h.y * 9.0) * 0.9, f.y) : step(0.17, abs(f.x - 0.5)));
			float folds = h2.y > 0.55 ? 0.8 + 0.2 * step(0.35, fract(lp.y / 0.07)) : 0.72 + 0.28 * sin(along * 46.0);
			g = mix(g, light * on * folds * mix(0.12, 0.42, h.y) * smoothstep(1.1, 0.2, length(f - vec2(h.y, 0.6))), drawn);
		}
		glow = g * pane;
		if (shop > 0.5) NORMAL = normalize(mix(NORMAL, normalize(ahead), pane)); // flat glass: the model is dented here
		c = mix(c, vec3(0.012, 0.014, 0.017), pane);
		rough = mix(rough, 0.09, pane);
	}
	if (glass < 0.5) {
		if (far < 45.0) nt = mix(textureGrad(normal_tex, UV, dFdx(UV), dFdy(UV)).rgb, vec3(0.5, 0.5, 1.0), pane);
		NORMAL_MAP = nt;
		NORMAL_MAP_DEPTH = 1.0;
	}
	vec3 bump = nt * 2.0 - 1.0;
	vec3 light = lamps(lp, normalize(n + vec3(bump.x, bump.y, 0.0) * 0.5));
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.4;
	EMISSION = c * light + glow;
}
