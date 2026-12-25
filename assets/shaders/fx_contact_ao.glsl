#[compute]
#version 450
// Contact shading from the depth picture alone, so no extra pass over the whole scene is needed for surface normals.
// Mode 0 measures it at half size, mode 1 smooths it and darkens the picture.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D depth_tex;
layout(set = 0, binding = 1) uniform sampler2D ao_tex;
layout(rgba16f, set = 0, binding = 2) uniform restrict image2D dst;
layout(push_constant, std430) uniform P {
	vec2 size;     // full internal size
	vec2 lens;     // view-space width and height at one metre, halved
	vec2 z;        // distance = z.x / (z.y - 2 depth)
	float radius;  // metres
	float strength;
	float lit;     // brightness of a sunlit surface: direct light keeps most of its strength
	float phase;
	float mode;
	float last;    // metres where the effect has faded out
} p;

float dist_at(ivec2 q) { return p.z.x / (p.z.y - 2.0 * texelFetch(depth_tex, q, 0).r); }
vec3 view_at(ivec2 q) { return vec3(((vec2(q) + 0.5) / p.size * 2.0 - 1.0) * p.lens, 1.0) * dist_at(q); }

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	ivec2 full = ivec2(p.size);
	if (p.mode < 0.5) {
		ivec2 c = px * 2 + 1;
		if (any(greaterThanEqual(c, full))) return;
		vec3 v = view_at(c);
		float reach = p.radius / (v.z * p.lens.y) * p.size.y * 0.5; // in pixels
		if (v.z > p.last || reach < 1.5) { imageStore(dst, px, vec4(1.0, v.z, 0.0, 0.0)); return; }
		vec3 l = view_at(c - ivec2(1, 0)), r = view_at(c + ivec2(1, 0)), u = view_at(c - ivec2(0, 1)), d = view_at(c + ivec2(0, 1));
		vec3 dx = abs(l.z - v.z) < abs(r.z - v.z) ? v - l : r - v;
		vec3 dy = abs(u.z - v.z) < abs(d.z - v.z) ? v - u : d - v;
		vec3 n = normalize(cross(dy, dx)); // towards the camera
		float grain = fract(52.9829189 * fract(dot(vec2(px) + p.phase * 5.588238, vec2(0.06711056, 0.00583715))));
		float sum = 0.0;
		const int N = 10;
		reach = min(reach, p.size.y * 0.14);
		for (int i = 0; i < N; i++) {
			float a = 6.2831853 * (grain + float(i) * 0.381966);
			float k = (float(i) + 0.3 + 0.7 * fract(grain * 7.0)) / float(N);
			ivec2 q = clamp(c + ivec2(round(vec2(cos(a), sin(a)) * max(k * reach, 1.5))), ivec2(0), full - 1);
			vec3 w = view_at(q) - v;
			float ww = dot(w, w);
			sum += max(dot(w, n) / sqrt(ww + 1e-6) - 0.10 - v.z * 0.002, 0.0) * max(1.0 - ww / (p.radius * p.radius), 0.0);
		}
		float ao = pow(clamp(1.0 - p.strength * sum / float(N), 0.0, 1.0), 1.5);
		imageStore(dst, px, vec4(mix(ao, 1.0, smoothstep(p.last * 0.4, p.last, v.z)), v.z, 0.0, 0.0));
		return;
	}
	if (any(greaterThanEqual(px, full))) return;
	float z = dist_at(px);
	if (z > p.last) return;
	vec2 at = (vec2(px) + 0.5) * 0.5 - 0.5;
	ivec2 b = ivec2(floor(at)) - 1;
	ivec2 most = full / 2 - 1;
	float sum = 0.0, all = 1e-4;
	for (int y = 0; y < 4; y++) for (int x = 0; x < 4; x++) {
		vec2 s = texelFetch(ao_tex, clamp(b + ivec2(x, y), ivec2(0), most), 0).rg;
		float w = max(1.0 - abs(s.g - z) / (0.04 * z + 0.05), 0.0) + 1e-3;
		sum += s.r * w; all += w;
	}
	float ao = sum / all;
	if (ao > 0.995) return;
	vec4 c = imageLoad(dst, px);
	float sunny = smoothstep(0.12, 0.6, dot(c.rgb, vec3(0.25, 0.6, 0.15)) / p.lit);
	imageStore(dst, px, vec4(c.rgb * mix(ao, 1.0, sunny * 0.75), c.a));
}
