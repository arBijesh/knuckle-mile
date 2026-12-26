shader_type spatial;
// Street buildings at night. Light from every street lamp is computed on the wall, so long streets stay lit
// without real lights. INSTANCE_CUSTOM = (road distance modulo two lamp spacings, side, seed, unused).
// Local +Z faces the road; glass shows rooms with real depth, lit or dark.
render_mode specular_schlick_ggx;
#include "res://assets/shaders/road_town.gdshaderinc"
uniform sampler2D albedo_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D normal_tex : repeat_enable, filter_linear_mipmap_anisotropic, hint_normal;
uniform sampler2D rough_tex : repeat_enable, filter_linear_mipmap, hint_default_white;
uniform vec3 base : source_color = vec3(1.0);
uniform int coat = 0; // paint over the scan: 0 none, 1 the building's own lime wash, 2 oil paint on wood, 3 whitewash
uniform float level = 1.0; // 1 / how bright the scan is on average
uniform float high = 13.0; // top of the wall
uniform float glass = 0.0;
uniform sampler2DArray flat_tex : source_color, repeat_disable, filter_linear_mipmap; // furnished rooms, tools/modeling/shop_rooms.py
uniform float front = 6.0; // metres from the origin to the front wall
uniform float gap = 4.0; // metres from the pavement edge to the front wall
uniform float lit = 0.46;
varying vec3 lp;
varying vec3 ln;
varying vec3 lv; // from the camera to the surface, in the building's own axes
varying flat vec3 ins;
varying flat vec3 paint;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	ins = INSTANCE_CUSTOM.rgb;
	paint = COLOR.rgb;
	lv = ((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD) * mat3(MODEL_MATRIX);
}

void fragment() {
	float far = -VERTEX.z;
	vec3 nB = texture(noise_tex, vec2(lp.x + lp.z, lp.y) * 0.06 + ins.z).rgb;
	vec3 tex = texture(albedo_tex, UV).rgb, c = tex * base, nt = vec3(0.5, 0.5, 1.0);
	float grey = mix(1.0, dot(c, vec3(0.333)) * level, 0.55); // the scan's own marks, under fresh paint
	float rough = 0.8, pane = glass;
	vec3 n = normalize(ln);
	bool side = abs(n.x) > abs(n.z);
	float along = side ? lp.z : lp.x;
	vec3 into = side ? vec3(lv.z, lv.y, -sign(n.x) * lv.x) : vec3(lv.x, lv.y, -sign(n.z) * lv.z);

	vec3 h0 = vec3(hash2(vec2(floor(ins.z * 211.0), 4.0)), hash1(ins.z * 57.0));
	if (coat == 1) { // lime wash, thin and patchy, with an older colour under it
		vec3 old = mix(paint.gbr, vec3(0.42, 0.38, 0.31), 0.6);
		c = mix(paint, mix(paint, vec3(0.62, 0.60, 0.55), 0.35), smoothstep(0.35, 0.65, nB.g)) * grey;
		c = mix(c, old * 0.75, smoothstep(0.66, 0.74, nB.b * 0.7 + texture(noise_tex, vec2(along, lp.y) * 0.31 + ins.z).r * 0.3) * 0.7);
	} else if (coat == 2) {
		c = (h0.x < 0.3 ? vec3(0.030, 0.120, 0.085) : (h0.x < 0.6 ? vec3(0.035, 0.100, 0.190) : (h0.x < 0.8 ? vec3(0.30, 0.285, 0.25) : vec3(0.13, 0.055, 0.025)))) * clamp(grey, 0.4, 1.6);
	} else if (coat == 3) {
		c = mix(vec3(0.46, 0.44, 0.39), paint * 0.7, step(0.5, h0.y) * 0.8) * clamp(grey, 0.5, 1.4);
	}
	if (coat == 1 || coat == 3) { // rain runs down from the roof edge and from under every row of windows
		float run = texture(noise_tex, vec2(along * 0.34, lp.y * 0.016) + ins.z).g, fine = texture(noise_tex, vec2(along * 1.3, lp.y * 0.045) - ins.z).r;
		float where = texture(noise_tex, vec2(along * 0.045, 0.3) + ins.z * 5.0).b; // only parts of a wall stay wet
		float from_top = exp((lp.y - high) * 0.42), from_sill = 1.0 - fract((4.25 - lp.y) / 3.0);
		float wet = smoothstep(0.46, 0.74, run * 0.72 + fine * 0.28 + from_top * 0.20) * smoothstep(0.36, 0.60, where + from_top * 0.12);
		c = mix(c, c * 0.35 + vec3(0.018, 0.019, 0.016), wet * clamp(from_top + from_sill * 0.45, 0.0, 1.0) * 0.85 * step(abs(n.y), 0.5));
	}
	c *= mix(0.80, 1.10, nB.r) * mix(0.50, 1.0, smoothstep(0.0, 1.6, lp.y));
	if (far < 45.0) rough = clamp(textureGrad(rough_tex, UV, dFdx(UV), dFdy(UV)).g, 0.35, 1.0);

	vec3 glow = vec3(0.0);
	if (pane > 0.01) {
		vec2 at = vec2(along + 60.0, lp.y - 0.75) / 3.0;
		vec2 cell = floor(at), f = fract(at);
		float who = floor(ins.z * 911.0) + (side ? 31.0 : 0.0);
		vec2 h = hash2(cell + who), h2 = hash2(cell.yx + floor(ins.z * 377.0) + 7.0);
		float on = step(1.0 - lit * mix(0.35, 1.25, fract(ins.z * 17.0)), h.x);
		vec3 light = mix(vec3(1.0, 0.52, 0.22), vec3(1.0, 0.80, 0.56), h.y);
		light = mix(light, vec3(0.62, 0.80, 1.0), step(0.86, h2.x));
		into = normalize(into);
		vec3 q = room_at(vec3(f * 3.0, 0.0), into, vec3(3.0, 3.0, 3.4), 3.4);
		float mip = log2(max(length(lv) * 0.10, 1.0));
		vec3 g = light * 1.5 * on * mix(0.45, 1.35, h2.y * h2.y) * textureLod(flat_tex, vec3(q.xy, floor(h2.y * 3.99)), mip).rgb;
		// blinds or curtains in about half of the rooms, glowing where the lamp stands behind them
		float drawn = step(0.48, h2.x) * (h2.y > 0.55 ? step(1.0 - fract(h.y * 9.0) * 0.9, f.y) : step(0.17, abs(f.x - 0.5)));
		float folds = h2.y > 0.55 ? 0.8 + 0.2 * step(0.35, fract(lp.y / 0.07)) : 0.72 + 0.28 * sin(along * 46.0);
		g = mix(g, light * on * folds * mix(0.12, 0.42, h.y) * smoothstep(1.1, 0.2, length(f - vec2(h.y, 0.6))), drawn);
		if (!side) { // iron bars before every window; far away only the light they take
			vec2 b = vec2(along / 0.115, lp.y / 0.42), w = max(fwidth(b), vec2(0.0001)), e = abs(fract(b) - 0.5);
			vec2 bar = smoothstep(vec2(0.44, 0.475) - w, vec2(0.44, 0.475) + w, e) * clamp(vec2(0.35) / w, 0.0, 1.0);
			bar = mix(vec2(0.11, 0.05), bar, clamp(vec2(0.5) / w, 0.0, 1.0));
			g *= 1.0 - 0.9 * max(bar.x, bar.y);
		}
		glow = g * pane;
		if (!side) { // the street mirrored in the pane, strongest at a flat angle
			vec3 v = normalize(lv);
			float mirror = 0.045 + 0.955 * pow(1.0 - clamp(-dot(v, n), 0.0, 1.0), 5.0);
			glow = mix(glow, street_mirror(ins, lp - vec3(0.0, 0.0, front), reflect(v, n), gap), mirror * pane);
		}
		c = mix(c, vec3(0.012, 0.014, 0.017), pane);
		rough = mix(rough, 0.09, pane);
	}
	if (glass < 0.5) {
		if (far < 45.0) nt = mix(textureGrad(normal_tex, UV, dFdx(UV), dFdy(UV)).rgb, vec3(0.5, 0.5, 1.0), pane);
		NORMAL_MAP = nt;
		NORMAL_MAP_DEPTH = 1.0;
	}
	vec3 bump = nt * 2.0 - 1.0;
	vec3 light = lamps(ins, lp - vec3(0.0, 0.0, front), normalize(n + vec3(bump.x, bump.y, 0.0) * 0.5), gap);
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.4;
	EMISSION = c * light + glow;
}
