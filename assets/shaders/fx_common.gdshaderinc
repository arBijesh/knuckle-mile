// Shared helpers: object-space triplanar so the materials work on meshes without UVs.
vec3 fx_tri_w(vec3 n) { vec3 w = pow(abs(n), vec3(4.0)); return w / (w.x + w.y + w.z + 1e-5); }
vec4 fx_tri(sampler2D t, vec3 p, vec3 w) {
	return texture(t, p.zy) * w.x + texture(t, p.xz) * w.y + texture(t, p.xy) * w.z;
}
// Whiteout-blended triplanar normal; returns an object-space normal.
vec3 fx_tri_normal(sampler2D t, vec3 p, vec3 n, vec3 w, float depth) {
	vec2 a = (texture(t, p.zy).xy * 2.0 - 1.0) * depth;
	vec2 b = (texture(t, p.xz).xy * 2.0 - 1.0) * depth;
	vec2 c = (texture(t, p.xy).xy * 2.0 - 1.0) * depth;
	return normalize(n + vec3(0.0, a.y, a.x) * w.x + vec3(b.x, 0.0, b.y) * w.y + vec3(c.x, c.y, 0.0) * w.z);
}
// Road film and splash, heavier low down and on upward faces that collect dust.
float fx_dirt(sampler2D noise, vec3 p, vec3 n, float amount, float low_y, float high_y) {
	float splash = 1.0 - smoothstep(low_y, high_y, p.y);
	float g = texture(noise, p.zy * 0.9).r * abs(n.x) + texture(noise, p.xz * 0.9).r * abs(n.y) + texture(noise, p.xy * 0.9).r * abs(n.z);
	float f = texture(noise, p.zy * 3.7 + p.xx).g;
	return clamp(amount * smoothstep(0.32, 0.85, g * 0.6 + f * 0.15 + splash * 0.55), 0.0, 1.0);
}
