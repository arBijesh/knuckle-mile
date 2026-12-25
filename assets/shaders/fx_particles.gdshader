shader_type particles;
render_mode keep_data;
// One process shader for every manually emitted effect.
// Emission CUSTOM: x life scale, y floor height (world), z random, w size scale.
// Draw CUSTOM: x age 0..1, y random, z spin angle, w size in metres.
uniform vec3 gravity = vec3(0.0, -9.8, 0.0);
uniform float drag = 1.0;
uniform float size_start = 0.2;
uniform float size_end = 1.0;
uniform float grow_curve = 0.5;
uniform float bounce = -1.0; // below zero: no floor
uniform float spin = 0.5;
uniform float stretch = 0.0; // seconds of travel drawn as a streak
uniform float stretch_max = 10.0; // longest streak in metres
uniform float tumble = 0.0;
uniform vec3 wind = vec3(0.0);
void start() {
	if (RESTART_POSITION) TRANSFORM[3].xyz = EMISSION_TRANSFORM[3].xyz;
	USERDATA1 = CUSTOM;
	USERDATA2 = vec4(0.0, (CUSTOM.z - 0.5) * 2.0, 0.0, 0.0);
	CUSTOM = vec4(0.0, USERDATA1.z, USERDATA1.z * TAU, size_start * USERDATA1.w);
	ACTIVE = true;
}
void process() {
	USERDATA2.x += DELTA;
	float age = USERDATA2.x / (LIFETIME * max(USERDATA1.x, 0.05));
	if (age >= 1.0) { ACTIVE = false; }
	VELOCITY += gravity * DELTA;
	VELOCITY = mix(wind, VELOCITY, exp(-drag * DELTA));
	float size = mix(size_start, size_end, pow(clamp(age, 0.0, 1.0), grow_curve)) * USERDATA1.w;
	if (bounce >= 0.0 && TRANSFORM[3].y < USERDATA1.y + 0.015 && VELOCITY.y < 0.0) {
		TRANSFORM[3].y = USERDATA1.y + 0.015;
		VELOCITY *= vec3(0.72, -bounce, 0.72);
		USERDATA2.y *= 0.6;
	}
	CUSTOM = vec4(clamp(age, 0.0, 1.0), USERDATA1.z, CUSTOM.z + USERDATA2.y * spin * DELTA, size);
	if (stretch > 0.0) {
		float s = length(VELOCITY);
		vec3 y = s > 0.01 ? VELOCITY / s : vec3(0.0, 1.0, 0.0);
		vec3 x = normalize(cross(y, vec3(0.13, 0.31, 0.94)));
		TRANSFORM[0].xyz = x * size;
		TRANSFORM[1].xyz = y * max(min(s * stretch, stretch_max), size);
		TRANSFORM[2].xyz = cross(x, y) * size;
	} else if (tumble > 0.0) {
		float a = CUSTOM.z * tumble;
		vec3 k = normalize(vec3(USERDATA1.z - 0.5, 0.6, fract(USERDATA1.z * 7.3) - 0.5));
		float c = cos(a), s = sin(a);
		vec3 r = k * (1.0 - c);
		TRANSFORM[0].xyz = vec3(c + r.x * k.x, r.x * k.y + s * k.z, r.x * k.z - s * k.y) * size;
		TRANSFORM[1].xyz = vec3(r.y * k.x - s * k.z, c + r.y * k.y, r.y * k.z + s * k.x) * size * mix(0.3, 1.0, fract(USERDATA1.z * 3.1));
		TRANSFORM[2].xyz = vec3(r.z * k.x + s * k.y, r.z * k.y - s * k.x, c + r.z * k.z) * size * mix(0.4, 1.2, fract(USERDATA1.z * 5.7));
	}
}
