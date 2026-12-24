// Shared by the road shaders: repeat-free tiling, height blending and painted lamp light.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

vec2 hash2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}
float hash1(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

// Triangle-grid random offsets (after Heitz/Mikkelsen): three samples, no visible repeat.
void tri_grid(vec2 uv, out vec3 w, out vec2 o1, out vec2 o2, out vec2 o3) {
	vec2 s = mat2(vec2(1.0, 0.0), vec2(-0.57735027, 1.15470054)) * uv * 1.1;
	vec2 b = floor(s);
	vec3 t = vec3(fract(s), 0.0);
	t.z = 1.0 - t.x - t.y;
	vec2 v1, v2, v3;
	if (t.z > 0.0) { w = vec3(t.z, t.y, t.x); v1 = b; v2 = b + vec2(0.0, 1.0); v3 = b + vec2(1.0, 0.0); }
	else { w = vec3(-t.z, 1.0 - t.y, 1.0 - t.x); v1 = b + vec2(1.0); v2 = b + vec2(1.0, 0.0); v3 = b + vec2(0.0, 1.0); }
	o1 = hash2(v1); o2 = hash2(v2); o3 = hash2(v3);
	w = pow(w, vec3(5.0));
	w /= w.x + w.y + w.z;
}
vec4 tex3(sampler2D t, vec2 uv, vec2 dx, vec2 dy, vec3 w, vec2 o1, vec2 o2, vec2 o3) {
	// most pixels lie clearly inside one cell, so weak neighbours are not worth a fetch
	vec3 k = max(w - 0.10, 0.0);
	k /= k.x + k.y + k.z;
	vec4 c = vec4(0.0);
	if (k.x > 0.0) c += textureGrad(t, uv + o1, dx, dy) * k.x;
	if (k.y > 0.0) c += textureGrad(t, uv + o2, dx, dy) * k.y;
	if (k.z > 0.0) c += textureGrad(t, uv + o3, dx, dy) * k.z;
	return c;
}
vec3 unpack_n(vec4 t) { vec2 n = t.rg * 2.0 - 1.0; return vec3(n, sqrt(max(1.0 - dot(n, n), 0.0))); }
// keeps the brighter (higher) layer on top where two layers meet
float height_mix(float a, float h_under, float h_over, float sharp) {
	return clamp((a * 2.0 - 1.0 + (h_over - h_under)) * sharp + 0.5, 0.0, 1.0);
}

uniform float lamp_every = 0.0;
uniform float lamp_x = 7.0;
uniform vec3 lamp_col : source_color = vec3(1.0, 0.7, 0.4);
uniform float lamp_energy = 0.0;

// Light pools under the street lamps. p = (metres right of centre, metres along the road).
float lamp_pool(vec2 p) {
	if (lamp_every <= 0.0) return 0.0;
	float n = floor(p.y / lamp_every + 0.5);
	float sum = 0.0;
	for (float i = -1.0; i <= 1.0; i += 1.0) {
		float k = n + i;
		float side = mod(k, 2.0) < 0.5 ? 1.0 : -1.0;
		vec2 d = (p - vec2(side * (lamp_x - 2.2), k * lamp_every)) / vec2(9.0, 10.5);
		sum += 1.0 / pow(1.0 + dot(d, d), 2.0) * smoothstep(3.4, 1.0, length(d));
	}
	return sum;
}
