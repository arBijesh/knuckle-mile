shader_type spatial;
// The dark patch where a vehicle keeps the sky and the lamps off the road. It multiplies the finished road, so it also
// works under painted lamp light and on wet tarmac. It stays on the road while the body flies and opens up with height.
render_mode blend_mul, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float amount : hint_range(0.0, 1.0) = 0.75; // more under cloud and at night than in full sun
instance uniform vec4 foot = vec4(0.55, 1.9, 0.85, 0.0); // width, length, strength, metres in the air
varying vec2 p;
varying float gone;
void vertex() {
	vec2 grow = foot.xy * 0.5 + vec2(0.50, 0.75) + foot.w * 0.2;
	p = VERTEX.xz * 2.0 * grow;
	vec4 v = MODELVIEW_MATRIX * vec4(p.x, 0.02, p.y, 1.0);
	gone = smoothstep(95.0, 60.0, -v.z);
	v.xyz *= 1.0 - 0.02 / max(length(v.xyz), 1.0) - 0.0025; // towards the eye, clear of the road's crown
	POSITION = PROJECTION_MATRIX * v;
}
void fragment() {
	vec2 h = foot.xy * 0.5;
	float soft = 0.55 + foot.w * 0.2;
	float body = smoothstep(soft, -0.30, length(max(abs(p) - h * 0.75, 0.0)) - 0.12);
	// a two-wheeler touches the road in two narrow places, and those are darkest
	float two = step(foot.x, 0.8) * (1.0 - smoothstep(0.0, 0.25, foot.w));
	float tyre = two * exp(-dot(vec2(p.x / 0.13, (abs(p.y) - h.y * 0.74) / 0.24), vec2(p.x / 0.13, (abs(p.y) - h.y * 0.74) / 0.24)));
	float k = max(body * 0.92 / (1.0 + foot.w * 0.4), tyre * 0.95) * foot.z * amount * gone;
	ALBEDO = vec3(1.0 - k);
}
