shader_type canvas_item;
render_mode blend_mul, unshaded;
// Vignette and film grain as a multiply blend: no screen read, so almost free.
uniform float vignette = 0.10;
uniform float grain = 0.03;
float h(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float v = 1.0 - vignette * smoothstep(0.35, 2.0, dot(p, p));
	vec2 q = floor(FRAGCOORD.xy) + fract(floor(TIME * 24.0) * vec2(0.7548, 0.5698)) * 997.0;
	float g = 1.0 - grain * (h(q) * 0.5 + h(q + 71.0) * 0.5);
	COLOR = vec4(vec3(v * g), 1.0);
}
