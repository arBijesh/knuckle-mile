shader_type spatial;
// The roadside kit (tools/modeling/road_kit_in.py). COLOR = paint, alpha 1 on worn edges.
// UV2.x = finish: 0 paint on masonry, 1 bare concrete, 2 cut stone, 3 cloth and flowers, 4 zinc, 5 glazed, 6 small bulb,
// 7 paint of this year on plaster.
// UV2.y = 1 where the road's own colour goes (head of a kilometre stone).
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 splash : source_color = vec3(0.46, 0.38, 0.30); // soil thrown up by the rain
uniform vec3 trim : source_color = vec3(0.91, 0.69, 0.11);
uniform float bulbs = 0.0;
varying vec3 lp;
varying vec3 ln;
varying float seed;
varying flat float kind;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	seed = INSTANCE_CUSTOM.x;
	kind = UV2.x;
}

void fragment() {
	vec3 w = abs(ln);
	bool top = w.y > max(w.x, w.z);
	vec2 u = top ? lp.xz : (w.x > w.z ? lp.zy : lp.xy);
	vec2 at = u + seed * vec2(13.7, 5.3);
	vec3 a = texture(noise_tex, at * 0.21).rgb, b = texture(noise_tex, at * 1.15 + 0.3).rgb;
	vec3 paint = pow(mix(COLOR.rgb, trim, UV2.y), vec3(2.2));
	vec3 n = ln, col = paint;
	float rough = 0.92, metal = 0.0, spec = 0.35;
	float near = 1.0 - smoothstep(12.0, 30.0, length(VERTEX));
	vec3 raw = vec3(0.235, 0.215, 0.185) * mix(0.75, 1.25, b.b);
	float bump = 0.0;
	if (kind < 2.5) {
		float runs = texture(noise_tex, vec2(at.x * 1.7, at.y * 0.11)).r;
		if (kind < 0.5) {
			float chip = smoothstep(0.585, 0.615, a.r * 0.42 + b.g * 0.50 + COLOR.a * 0.085);
			col = mix(paint * mix(0.80, 1.05, b.r), raw, chip);
			bump = 0.10;
		} else if (kind < 1.5) {
			col = paint * mix(0.62, 1.22, a.g) * mix(0.80, 1.18, b.r);
			bump = 0.16;
		} else {
			// courses of squared stone, every block with its own tone
			vec2 g = vec2(u.x / 0.92, u.y / 0.43);
			g.x += 0.5 * mod(floor(g.y), 2.0) + 0.17 * sin(floor(g.y) * 2.3);
			vec2 f = abs(fract(g) - 0.5) * vec2(0.92, 0.43);
			float edge = min(0.46 - f.x, 0.215 - f.y), aa = max(fwidth(u.x), fwidth(u.y));
			float joint = (1.0 - smoothstep(0.012, 0.020 + aa, edge)) * (1.0 - smoothstep(0.05, 0.25, aa));
			float tone = fract(sin(dot(floor(g), vec2(12.99, 78.23))) * 43758.5);
			col = paint * mix(0.68, 1.22, tone) * mix(0.75, 1.2, b.r) * mix(0.8, 1.15, a.g) * (1.0 - joint * 0.62);
			bump = 0.24;
		}
		if (!top) col *= mix(1.0, 0.52, smoothstep(0.50, 0.72, runs * 0.75 + a.b * 0.3)); // rain runs black down old walls
		else col *= mix(0.62, 1.0, b.g);
		float low = 1.0 - smoothstep(0.0, 0.42, lp.y + (b.b - 0.5) * 0.35);
		if (lp.y > -2.0) col = mix(col, splash * mix(0.6, 1.1, b.g), low * 0.72);
	} else if (kind < 3.5) {
		col = paint * mix(0.72, 1.10, b.r) * mix(0.85, 1.08, a.g);
		spec = 0.15;
	} else if (kind < 4.5) {
		col = mix(paint * mix(0.7, 1.1, a.g), vec3(0.16, 0.075, 0.035), smoothstep(0.56, 0.70, a.r * 0.5 + b.g * 0.5) * 0.7);
		metal = 0.35;
		rough = 0.62;
	} else if (kind < 6.5) {
		rough = 0.18;
		spec = 0.5;
	} else {
		col = paint * mix(0.84, 1.06, b.r) * mix(0.90, 1.04, a.g);
		if (!top) col *= mix(1.0, 0.80, smoothstep(0.52, 0.74, texture(noise_tex, vec2(at.x * 1.7, at.y * 0.11)).r * 0.75 + a.b * 0.3));
		col = mix(col, splash * mix(0.6, 1.1, b.g), (1.0 - smoothstep(-0.05, 0.30, lp.y + (b.b - 0.5) * 0.35)) * 0.45);
		rough = 0.80;
		bump = 0.06;
	}
	if (near * bump > 0.0) {
		const float D = 1.0 / 256.0;
		vec2 q = at * 1.15 + 0.3;
		vec2 d = vec2(texture(noise_tex, q + vec2(D, 0.0)).g, texture(noise_tex, q + vec2(0.0, D)).g) - b.g;
		d *= bump * near * 14.0;
		n = normalize(n - (top ? vec3(d.x, 0.0, d.y) : (w.x > w.z ? vec3(0.0, d.y, d.x) : vec3(d, 0.0))));
	}
	ALBEDO = min(col, vec3(0.78));
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
	if (kind > 2.5 && kind < 3.5) BACKLIGHT = paint * 0.30;
	EMISSION = paint * step(5.5, kind) * step(kind, 6.5) * bulbs;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
}
