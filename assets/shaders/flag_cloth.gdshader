shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// One mesh, one material, one draw call per flag: cloth, sleeve, pole and foot.
// Mesh space: UV = 0..1 along the flag image (u from the pole, v from the top edge).
// UV2.x = part (0 cloth, 1 sleeve, 2 metal, 3 rubber); UV2.y = 1 when the vertex hangs from the pole top.
// The cloth is integrated along its length, so it bends and drapes but never stretches.

uniform sampler2D flag_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 metal_color : source_color = vec3(0.60, 0.61, 0.62);
uniform float translucency : hint_range(0.0, 1.0) = 0.30;
uniform float weave_per_m = 900.0;

instance uniform vec4 air = vec4(0.0, 0.0, 6.0, 0.0);      // airflow in flag space, m/s; w = seed
instance uniform vec4 form = vec4(0.24, 0.6, 0.0, 0.1);    // flag height m, pole length m, turning curl, dust
instance uniform vec4 ground = vec4(0.0, 1.0, 0.0, 0.0);   // plane in flag space the cloth may not cross

const float ASPECT = 1.5;
const int STEPS = 10;

varying float part;
varying vec3 tan_u;
varying vec3 tan_v;

vec3 pole_at(float y, vec3 down_wind, float speed) {
	float t = clamp(y / form.y, 0.0, 1.0);
	float bend = min(speed * speed * 0.000045, 0.085);
	bend += sin(TIME * TAU * 4.7 + air.w) * 0.004 * smoothstep(8.0, 30.0, speed);
	return vec3(0.0, y, 0.0) + down_wind * bend * form.y * t * t;
}

// s in flag heights from the pole, v from the top edge. Returns the point; dir is the cloth direction there.
vec3 cloth_at(float s, float v, vec3 wind_dir, float speed, vec3 g, out vec3 dir) {
	float h = form.x;
	vec3 p = pole_at(form.y - 0.012 - v * h, wind_dir, speed);
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), wind_dir));
	float push = speed * speed * 0.07 + mix(0.22, 0.72, abs(g.y)); // a flag on an upright pole never folds up completely
	float calm = 1.0 - smoothstep(1.0, 6.0, speed);
	// Fixed frequencies that cross-fade with airspeed: no phase jumps, and motion vectors stay right.
	float a_slow = 0.50 * smoothstep(0.3, 3.0, speed) * (1.0 - smoothstep(5.0, 15.0, speed)) + 0.06;
	float a_mid = 0.42 * smoothstep(3.0, 9.0, speed) * (1.0 - 0.55 * smoothstep(14.0, 32.0, speed));
	float a_fast = 0.40 * smoothstep(10.0, 26.0, speed);
	float gust = 0.80 + 0.20 * sin(TIME * TAU * 0.31 + air.w * 3.1) + 0.14 * sin(TIME * TAU * 0.83 + air.w * 1.7);
	float t = TIME * TAU;
	// The wake of the vehicle swings the whole cloth from side to side.
	float sway = (0.20 * sin(t * 0.47 + air.w * 2.9) + 0.15 * sin(t * 1.13 + air.w * 1.1)) * smoothstep(2.0, 9.0, speed);
	float k = air.w;
	float ds = s / float(STEPS);
	dir = wind_dir;
	for (int i = 0; i < STEPS; i++) {
		float x = (float(i) + 0.5) * ds;
		float free = x / ASPECT;
		float env = smoothstep(0.0, 0.32, x) * (0.45 + 0.75 * free);
		float a = a_slow * gust * sin(3.1 * x - t * 0.90 + 1.3 * v + k);
		a += a_mid * gust * (sin(4.9 * x - t * 2.60 + 0.9 * v + k * 1.9) + 0.42 * sin(8.1 * x - t * 3.70 - 1.6 * v + k * 0.7));
		a += a_fast * gust * (sin(6.0 * x - t * 6.40 + 1.1 * v + k * 1.3) + 0.45 * sin(10.5 * x - t * 9.10 - 1.4 * v + k * 2.3));
		// Slack cloth gathers into folds that run down from the top corner.
		a += calm * (0.95 * sin(8.5 * x + 3.4 * v + k * 2.0 + 0.25 * sin(t * 0.21 + k)) + 0.35 * sin(15.0 * x - 4.0 * v + k));
		a = a * env + form.z * free + sway * smoothstep(0.0, 0.22, x);
		float pitch = 0.10 * env * sin(5.4 * x - t * 3.10 + 2.2 * v + k * 0.6) * smoothstep(3.0, 12.0, speed);
		vec3 along = wind_dir * push + g * (0.45 + 0.55 * free) * (1.0 + 0.10 * sin(t * 0.43 + k) * calm);
		along = normalize(along + vec3(0.0, pitch * push, 0.0));
		dir = normalize(along * cos(a) + side * sin(a));
		vec3 next = p + dir * ds * h;
		float gap = dot(next, ground.xyz) + ground.w - 0.006;
		if (gap < 0.0) {
			dir = normalize(dir - ground.xyz * min(dot(dir, ground.xyz), 0.0) + wind_dir * 0.05);
			next = p + dir * ds * h;
			next += ground.xyz * max(0.0, 0.006 - dot(next, ground.xyz) - ground.w);
		}
		p = next;
	}
	return p;
}

void vertex() {
	part = UV2.x;
	float speed = length(air.xyz);
	vec3 wind_dir = vec3(air.x, 0.0, air.z);
	wind_dir = length(wind_dir) > 0.05 ? normalize(wind_dir) : vec3(0.0, 0.0, 1.0);
	mat3 to_world = mat3(MODEL_MATRIX);
	vec3 g = vec3(0.0, -1.0, 0.0) * to_world; // orthonormal: gravity in flag space
	if (part < 0.5) {
		vec3 du;
		vec3 du2;
		float s = UV.x * ASPECT;
		vec3 p = cloth_at(s, UV.y, wind_dir, speed, g, du);
		float e = UV.y > 0.5 ? -0.03 : 0.03;
		vec3 q = cloth_at(s, UV.y + e, wind_dir, speed, g, du2);
		vec3 dv = normalize((q - p) * sign(e) + vec3(0.0, -1e-5, 0.0));
		VERTEX = p;
		NORMAL = normalize(cross(dv, du)); // front side faces -X when the cloth streams along +Z
		tan_u = normalize(to_world * du);
		tan_v = normalize(to_world * dv);
	} else {
		float y = VERTEX.y + UV2.y * form.y - (part < 1.5 ? UV.y * form.x : 0.0);
		vec3 round = vec3(VERTEX.x, 0.0, VERTEX.z);
		// Never thinner than about a pixel, so distant poles do not crawl.
		if (PROJECTION_MATRIX[3][3] < 0.5) {
			float dist = distance((MODEL_MATRIX * vec4(0.0, y, 0.0, 1.0)).xyz, CAMERA_POSITION_WORLD);
			float px = dist / (VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1][1]));
			round *= max(1.0, px * 0.9 / 0.004);
		}
		VERTEX = pole_at(y, wind_dir, speed) + round;
		tan_u = normalize(to_world * vec3(NORMAL.z, 0.0, -NORMAL.x) + vec3(1e-5));
		tan_v = to_world * vec3(0.0, -1.0, 0.0);
	}
}

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1130));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 43.7);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	if (part > 1.5) {
		bool rubber = part > 2.5;
		ALBEDO = rubber ? vec3(0.022) : metal_color;
		METALLIC = rubber ? 0.0 : 1.0;
		ROUGHNESS = rubber ? 0.75 : 0.27;
	} else {
		// Print the right way round for whoever is looking: on the far side the pole is at the viewer's right.
		vec2 uv = UV;
		if (part < 0.5 && !FRONT_FACING) {
			uv.x = 1.0 - uv.x;
		}
		vec3 print_col = texture(flag_tex, uv).rgb;
		vec2 m = vec2(UV.x * ASPECT, UV.y) * form.x; // metres on the cloth
		vec2 size = vec2(ASPECT, 1.0) * form.x;
		vec2 edge = min(m, size - m);
		float hem = 1.0 - smoothstep(0.0055, 0.0065, min(edge.x, edge.y));
		float stitch = (1.0 - smoothstep(0.0004, 0.0012, abs(min(edge.x, edge.y) - 0.0055))) * step(0.35, fract((edge.x < edge.y ? m.y : m.x) * 330.0));
		// Plain weave: threads pass over and under. Fades out before it can alias.
		vec2 w = m * weave_per_m;
		float near = 1.0 - smoothstep(0.18, 0.55, max(fwidth(w.x), fwidth(w.y)));
		vec2 cell = fract(w) - 0.5;
		float over = mod(floor(w.x) + floor(w.y), 2.0);
		vec2 tilt = over > 0.5 ? vec2(cell.x * 0.35, cell.y) : vec2(cell.x, cell.y * 0.35);
		vec2 bump = tilt * 0.55 * near;
		// Soft creases left from folding and handling.
		vec2 c = m * vec2(38.0, 30.0) + air.w * 7.0;
		float n0 = noise(c) + 0.5 * noise(c * 2.7);
		float nx = noise(c + vec2(0.15, 0.0)) + 0.5 * noise((c + vec2(0.15, 0.0)) * 2.7);
		float ny = noise(c + vec2(0.0, 0.15)) + 0.5 * noise((c + vec2(0.0, 0.15)) * 2.7);
		bump += vec2(n0 - nx, n0 - ny) * 0.55;
		vec3 tu = (VIEW_MATRIX * vec4(tan_u, 0.0)).xyz;
		vec3 tv = (VIEW_MATRIX * vec4(tan_v, 0.0)).xyz;
		NORMAL = normalize(NORMAL + tu * bump.x + tv * bump.y);
		// Neutral, light wear only: the printed colours stay as supplied.
		float dust = form.w * (0.4 * n0 + 0.6 * smoothstep(0.55, 1.0, UV.x));
		float shade = (1.0 - 0.10 * dust) * (1.0 - 0.10 * stitch) * (1.0 - 0.10 * near * dot(cell, cell));
		ALBEDO = print_col * shade;
		ROUGHNESS = 0.72 + 0.1 * dust;
		SPECULAR = 0.28;
		float through = translucency * (1.0 - 0.55 * hem) * (part < 0.5 ? 1.0 : 0.0);
		BACKLIGHT = print_col * through;
	}
}
