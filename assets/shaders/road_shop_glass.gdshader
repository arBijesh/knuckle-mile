shader_type spatial;
// Panes of the shop rows: a painted room with real depth, a window display in front of it, the street mirrored on top.
// UV = metres in the room, UV2 = (0 shop or 1 flat, shop number + 4 * window). INSTANCE_CUSTOM as in road_shop.
render_mode specular_schlick_ggx;
#include "res://assets/shaders/road_town.gdshaderinc"
uniform sampler2DArray room_tex : source_color, repeat_disable, filter_linear_mipmap;
uniform sampler2DArray show_tex : source_color, repeat_disable, filter_linear_mipmap;
uniform sampler2DArray flat_tex : source_color, repeat_disable, filter_linear_mipmap;
uniform float gap = 4.2;
varying vec3 lp;
varying vec3 ln;
varying vec3 lv;
varying flat vec4 ins;
varying flat vec2 id;
varying flat vec2 kind; // (state, trade)

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	ins = INSTANCE_CUSTOM;
	id = UV2;
	kind = shop_kind(ins, mod(id.y, 4.0));
	lv = ((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD) * mat3(MODEL_MATRIX);
}

void fragment() {
	vec3 v = normalize(lv), n = normalize(ln), c = vec3(0.010, 0.012, 0.014), glow;
	float unit = mod(id.y, 4.0), rough = 0.06, face = clamp(-dot(v, n), 0.0, 1.0), clear = 1.0;
	float mip = log2(max(length(lv) * 0.12 / max(face, 0.15), 1.0)); // sharper than the panes' own slope would allow
	vec3 into = vec3(v.x, v.y, -v.z);
	if (id.x < 0.5) {
		float state = kind.x, trade = kind.y, z0 = max(-lp.z, 0.0);
		vec3 at = vec3(UV, z0);
		if (state > 7.5 && state < 8.5 && z0 < 0.5) { // roller shutter
			float w = fwidth(UV.y / 0.085), r = fract(UV.y / 0.085), dirt = texture(noise_tex, UV * 0.21 + ins.z).r;
			vec3 nn = normalize(n + vec3(0.0, sin(r * 6.2832) * 0.75 * (1.0 - smoothstep(0.3, 0.9, w)), 0.0));
			c = mix(vec3(0.22, 0.22, 0.215), hash1(ins.z * 43.0 + unit) < 0.5 ? vec3(0.055, 0.15, 0.25) : vec3(0.07, 0.19, 0.13), step(0.45, hash1(ins.z * 71.0 + unit))) * mix(0.55, 1.15, dirt);
			c *= mix(0.45, 1.0, smoothstep(0.0, 0.16, r)) * mix(0.6, 1.0, smoothstep(0.5, 1.2, UV.y));
			c = mix(c, vec3(0.11, 0.055, 0.028), smoothstep(0.66, 0.74, texture(noise_tex, UV * vec2(0.5, 0.12) + ins.z * 3.0).b) * 0.4);
			glow = c * lamps(ins.xyz, lp, nn, gap) * mix(0.55, 1.0, smoothstep(3.0, 2.3, UV.y));
			rough = 0.55; clear = 0.0;
		} else {
			vec3 q = room_at(at, into, vec3(5.5, 3.2, 4.5), 4.5);
			glow = textureLod(room_tex, vec3(q.xy, trade), mip).rgb;
			glow *= mix(1.25, 0.95, q.z / 4.5);
			// the display stands half a metre behind the front pane
			float t = (0.5 - z0) / max(into.z, 0.02);
			vec2 d = (at + into * t).xy / vec2(5.5, 3.2);
			if (t > 0.0 && d.x > 0.0 && d.x < 1.0 && d.y > 0.0) {
				vec4 s = textureLod(show_tex, vec3(d.x, 1.0 - d.y, trade), mip);
				glow = mix(glow, s.rgb * 0.85, smoothstep(0.25, 0.75, s.a));
			}
			glow *= state > 7.5 ? vec3(0.030, 0.034, 0.042) : vec3(trade == 3.0 ? 0.55 : (trade == 1.0 ? 0.85 : (trade == 2.0 ? 1.9 : 1.35)));
		}
	} else { // a flat upstairs
		float who = id.y + floor(ins.z * 911.0);
		vec2 h = hash2(vec2(who, 3.0)), h2 = hash2(vec2(who, 8.0));
		float on = step(0.58, h.x);
		vec3 q = room_at(vec3(UV, 0.0), into, vec3(3.0, 3.0, 3.4), 3.4);
		glow = textureLod(flat_tex, vec3(q.xy, floor(h2.y * 3.99)), mip).rgb * mix(0.35, 1.25, h.y);
		vec2 f = vec2((UV.x - 1.5) / 1.1, (UV.y - 0.75) / 1.75);
		float drawn = step(0.40, h2.x) * (h2.y > 0.55 ? step(fract(h.y * 9.0) * 0.9, f.y) : step(0.17 + 0.25 * h.y, abs(f.x)));
		float folds = h2.y > 0.55 ? 0.8 + 0.2 * step(0.35, fract(UV.y / 0.07)) : 0.72 + 0.28 * sin(UV.x * 46.0);
		vec3 cloth = mix(vec3(0.55, 0.36, 0.20), vec3(0.42, 0.40, 0.36), h.y) * folds;
		glow = mix(glow, cloth * mix(0.25, 0.7, h.y) * smoothstep(1.3, 0.1, length(f - vec2(h.y - 0.5, 0.6))), drawn) * on;
		vec2 b = vec2(UV.x / 0.115, UV.y / 0.42), w = max(fwidth(b), vec2(0.0001)); // iron bars, far away only the light they take
		vec2 bar = mix(vec2(0.11, 0.05), smoothstep(vec2(0.44, 0.475) - w, vec2(0.44, 0.475) + w, abs(fract(b) - 0.5)), clamp(vec2(0.5) / w, 0.0, 1.0));
		glow *= 1.0 - 0.9 * max(bar.x, bar.y);
		c = mix(c, cloth * 0.16, drawn);
		glow += c * lamps(ins.xyz, lp, n, gap) * drawn * 0.5;
	}
	if (clear > 0.5) {
		float mirror = 0.045 + 0.955 * pow(1.0 - face, 5.0);
		glow = glow * (1.0 - mirror) + street_mirror(ins.xyz, lp, reflect(v, n), gap) * mirror;
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	EMISSION = glow;
}
