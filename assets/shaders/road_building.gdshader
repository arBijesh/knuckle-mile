shader_type spatial;
// Buildings drawn from one unit box. INSTANCE_CUSTOM = (width, height, depth, seed).
render_mode diffuse_burley, specular_schlick_ggx;

uniform float lit = 0.22;
uniform float glow = 1.3;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;

varying flat vec4 dims;
varying vec2 wall;
varying float is_wall;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

void vertex() {
	dims = INSTANCE_CUSTOM;
	is_wall = 1.0 - step(0.5, abs(NORMAL.y));
	wall = vec2((abs(NORMAL.x) > 0.5 ? VERTEX.z * dims.z : VERTEX.x * dims.x) + 0.5 * dims.x, (VERTEX.y + 0.5) * dims.y);
}

void fragment() {
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	float seed = dims.w;
	float floor_h = 3.6 + fract(seed * 7.3) * 1.0;
	float bay = 3.0 + fract(seed * 3.7) * 2.4;
	vec2 g = vec2(wall.x / bay, wall.y / floor_h);
	vec2 cell = floor(g);
	vec2 f = fract(g);
	float aa = clamp(fwidth(g.x) * 1.2, 0.001, 0.5);
	float ab = clamp(fwidth(g.y) * 1.2, 0.001, 0.5);
	float ww = 0.14 + fract(seed * 11.0) * 0.16;
	float win = smoothstep(ww - aa, ww + aa, f.x) * smoothstep(ww - aa, ww + aa, 1.0 - f.x);
	win *= smoothstep(0.28 - ab, 0.28 + ab, f.y) * smoothstep(0.16 - ab, 0.16 + ab, 1.0 - f.y);
	win *= is_wall * step(1.0, cell.y) * step(wall.y, dims.y - 1.4);
	// glazing bars
	vec2 pane = abs(fract(f * vec2(3.0, 2.0)) - 0.5);
	float bars = smoothstep(0.44 - aa * 2.0, 0.47, pane.x) + smoothstep(0.45 - ab * 2.0, 0.48, pane.y);
	float glass = win * (1.0 - clamp(bars, 0.0, 1.0));
	float h = hash(cell + floor(seed * 970.0));
	// offices keep whole floors lit, flats only a room here and there; some towers are almost dark
	float busy = lit * mix(0.25, 1.7, fract(seed * 23.0)), row = hash(vec2(cell.y, floor(seed * 610.0)));
	float on = step(1.0 - busy, h) + step(0.55, fract(seed * 13.0)) * step(0.86, row) * step(0.25, h);
	on = min(on, 1.0) * mix(0.35, 1.0, hash(cell.yx + seed));
	vec3 warm = mix(vec3(1.0, 0.70, 0.40), vec3(0.78, 0.90, 1.0), step(0.70, hash(cell.yy + floor(seed * 130.0))));
	// room depth: brighter towards the ceiling light
	float room = mix(0.35, 1.0, smoothstep(0.3, 0.8, f.y)) * (0.6 + 0.4 * texture(noise_tex, cell * 0.17 + f * 0.05).r);

	float n1 = texture(noise_tex, wall * 0.03 + seed).r;
	float n2 = texture(noise_tex, wall * vec2(0.12, 0.02) + seed).r;
	float brick_on = step(0.45, fract(seed * 5.1));
	vec2 br = vec2(wall.x / 0.44 + 0.5 * mod(floor(wall.y / 0.15), 2.0), wall.y / 0.15);
	vec2 bf = abs(fract(br) - 0.5);
	float mortar = smoothstep(0.40, 0.46, bf.y) * (1.0 - smoothstep(0.1, 0.5, fwidth(br.y)));
	base *= mix(1.0, (0.78 + 0.44 * hash(floor(br))) * (1.0 - mortar * 0.35), brick_on * is_wall * (1.0 - smoothstep(0.3, 0.9, fwidth(br.y))));
	base *= mix(0.60, 1.0, n1) * mix(1.0, 0.62, smoothstep(0.50, 0.70, n2) * is_wall);
	float sill = (1.0 - smoothstep(0.0, 0.05 + ab, abs(f.y - 0.25))) * is_wall;
	base = mix(base, base * 1.3 + 0.01, sill * 0.35 * (1.0 - smoothstep(0.03, 0.15, ab)));
	ALBEDO = mix(base, vec3(0.02, 0.024, 0.03), win);
	ROUGHNESS = mix(0.9, 0.10, glass);
	vec3 spill = base * vec3(1.0, 0.62, 0.32) * exp(-max(wall.y, 0.0) * 0.22) * is_wall * 0.30 * (1.0 - win);
	EMISSION = warm * glass * on * glow * room * (0.25 + 0.75 * hash(cell * 1.7 + seed)) + spill;
}
