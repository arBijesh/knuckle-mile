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
uniform float tinted = 0.0; // 1 = takes the building's own paint colour, and brick on some buildings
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
	vec3 nC = texture(noise_tex, vec2((lp.x + lp.z) * 0.5, lp.y * 0.05) + ins.z).rgb;
	vec3 tex = texture(albedo_tex, UV).rgb, c = tex * base, nt = vec3(0.5, 0.5, 1.0);
	float grey = dot(c, vec3(0.333));
	c = mix(c, vec3(grey) * paint * 1.7, tinted * 0.88);
	float rough = 0.8, pane = glass;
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
	c *= mix(0.72, 1.15, nB.r) * (1.0 - smoothstep(0.50, 0.85, nC.g) * 0.25) * mix(0.50, 1.0, smoothstep(0.0, 1.6, lp.y));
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
