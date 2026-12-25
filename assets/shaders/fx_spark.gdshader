shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, cull_disabled, shadows_disabled, fog_disabled;
// Hot metal streak: white, then orange, then dull red. The quad is turned to the camera about its travel axis.
uniform float energy = 14.0;
varying flat vec4 inst;
varying vec4 col;
varying flat float thin;
void vertex() {
	inst = INSTANCE_CUSTOM; col = COLOR;
	vec3 c = MODEL_MATRIX[3].xyz;
	vec3 ax = MODEL_MATRIX[1].xyz;
	vec3 to = CAMERA_POSITION_WORLD - c;
	vec3 side = normalize(cross(ax, to) + vec3(1e-5));
	float w = max(inst.w, length(to) * 0.0007); // never thinner than about a pixel
	thin = inst.w / w; // a far spark is a pixel wide but dimmer, not a thick bright line
	vec3 p = c + side * VERTEX.x * w * 2.0 + ax * (VERTEX.y - 0.5);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}
void fragment() {
	float heat = pow(1.0 - inst.x, 1.5) * mix(0.6, 1.4, inst.y);
	vec3 c = mix(vec3(0.9, 0.10, 0.01), vec3(1.0, 0.62, 0.22), smoothstep(0.1, 0.9, heat));
	c = mix(c, vec3(1.0, 0.92, 0.75), smoothstep(0.8, 1.3, heat));
	float x = UV.x * 2.0 - 1.0;
	ALBEDO = c * col.rgb * energy * thin * heat * exp(-x * x * 5.0) * smoothstep(0.0, 0.15, UV.y) * smoothstep(1.0, 0.25, UV.y);
}
