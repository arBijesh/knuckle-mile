#[compute]
#version 450
// Two entry modes in one pipeline: mode 0 gathers into a scratch image, mode 1 copies it back.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D src;
layout(set = 0, binding = 1) uniform sampler2D depth_tex;
layout(set = 0, binding = 2) uniform sampler2D vel_tex;
layout(rgba16f, set = 0, binding = 3) uniform restrict writeonly image2D dst;
layout(push_constant, std430) uniform P {
	mat4 reproj;
	vec2 size;
	float scale;      // shutter time / frame time * user strength
	float max_len;    // longest smear, as a fraction of screen height
	float haze;       // heat shimmer strength
	float time;
	float near;
	float mode;
} p;

float lin(float d) { return p.near / max(d, 1e-6); } // Godot uses reversed Z.

// The part of the movement that comes from the camera alone.
vec2 still_at(vec2 uv, float d) {
	vec4 h = p.reproj * vec4(uv.x * 2.0 - 1.0, 1.0 - uv.y * 2.0, 1.0 - 2.0 * d, 1.0);
	vec2 q = h.xy / h.w;
	return uv - vec2(q.x * 0.5 + 0.5, 0.5 - q.y * 0.5);
}

vec2 velocity_at(vec2 uv, float d) {
	vec2 v = textureLod(vel_tex, uv, 0.0).xy;
	return v.x <= -0.999 && v.y <= -0.999 ? still_at(uv, d) : v; // static pixel when no temporal upscaler filled it in
}

// 1 on bikes and cars that move by themselves, 0 on the road and everything that stands on it.
float moves(vec2 uv, float d, vec2 v) {
	float own = length((v - still_at(uv, d)) * p.scale * p.size);
	return smoothstep(1.0, 4.0, own);
}

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (any(greaterThanEqual(vec2(px), p.size))) return;
	vec2 uv = (vec2(px) + 0.5) / p.size;
	if (p.mode > 0.5) { imageStore(dst, px, texelFetch(src, px, 0)); return; }

	float d = texelFetch(depth_tex, px, 0).r;
	float z = lin(d);
	if (p.haze > 0.0) {
		// Shimmer only low over distant ground; the sky and anything near stay still.
		float far = smoothstep(45.0, 260.0, z) * (1.0 - smoothstep(900.0, 2500.0, z));
		vec2 w = vec2(sin(uv.y * 520.0 - p.time * 9.0 + sin(uv.x * 63.0 + p.time * 2.3) * 2.0),
				sin(uv.y * 340.0 - p.time * 13.0 + uv.x * 91.0) * 0.6);
		vec2 h_uv = uv + w * far * p.haze / p.size.y;
		if (lin(textureLod(depth_tex, h_uv, 0.0).r) > 40.0) uv = h_uv;
	}
	vec2 v = velocity_at(uv, d);
	float body = z < 25.0 ? moves(uv, d, v) : 0.0;
	v *= p.scale;
	float aspect = p.size.x / p.size.y;
	float len = length(v * vec2(aspect, 1.0));
	v *= min(1.0, p.max_len / max(len, 1e-6));
	float len_px = min(len, p.max_len) * p.size.y;
	if (!(len_px > 0.75)) { imageStore(dst, px, textureLod(src, uv, 0.0)); return; }

	int n = clamp(int(len_px * 0.6), 3, 10);
	float j = fract(52.9829189 * fract(dot(vec2(px), vec2(0.06711056, 0.00583715))) + p.time * 7.13) - 0.5;
	vec4 sum = textureLod(src, uv, 0.0);
	float wsum = 1.0;
	for (int i = 0; i < n; i++) {
		float t = (float(i) + 0.5 + j) / float(n) - 0.5;
		vec2 q = uv + v * t;
		if (any(lessThan(q, vec2(0.0))) || any(greaterThan(q, vec2(1.0)))) continue;
		float qd = textureLod(depth_tex, q, 0.0).r;
		float qz = lin(qd);
		float w = 1.0;
		if (qz < z * 0.92 - 0.05) { // nearer: only smears over us if it is moving as well
			vec2 qv = velocity_at(q, qd) * p.scale;
			w = clamp(length(qv * vec2(aspect, 1.0)) / max(length(v * vec2(aspect, 1.0)), 1e-6), 0.0, 1.0);
			w *= w;
			// a spinning tyre keeps its outline: its tread must not wash over the road beside it
			if (qz < 25.0) w *= 1.0 - 0.9 * moves(q, qd, velocity_at(q, qd));
		} else if (qz > z * 1.06 + 0.12) w = 1.0 - body;
		sum += min(textureLod(src, q, 0.0), vec4(24.0)) * w;
		wsum += w;
	}
	imageStore(dst, px, sum / wsum);
}
