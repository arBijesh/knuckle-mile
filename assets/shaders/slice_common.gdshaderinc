// Shared by the slice shaders: repeat-free tiling and a few helpers.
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
	return textureGrad(t, uv + o1, dx, dy) * w.x + textureGrad(t, uv + o2, dx, dy) * w.y + textureGrad(t, uv + o3, dx, dy) * w.z;
}
vec3 unpack_n(vec4 t) { vec2 n = t.rg * 2.0 - 1.0; return vec3(n, sqrt(max(1.0 - dot(n, n), 0.0))); }
// keeps the brighter (higher) layer on top where two layers meet
float height_mix(float a, float h_under, float h_over, float sharp) {
	return clamp((a * 2.0 - 1.0 + (h_over - h_under)) * sharp + 0.5, 0.0, 1.0);
}
