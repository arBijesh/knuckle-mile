shader_type spatial;
// Strings of small bulbs. They face the camera and never get thinner than a pixel; what they gain in size far away they
// lose in strength, so a long street of them neither flickers nor glares. No real light.
// UV = corner, UV2 = (0 wire or 1 bulb, chance), NORMAL = way of the wire, COLOR = colour of the bulb.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, world_vertex_coords;
uniform float energy = 5.0;
varying float cov;
varying float bulb;
varying float glint;
void vertex() {
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	float px = length(cam - VERTEX) / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y); // half a pixel in metres
	bulb = UV2.x;
	glint = 0.75 + 0.5 * UV2.y;
	if (bulb > 0.5) {
		float r = max(0.055, px * 2.2);
		cov = 0.055 * 0.055 / (r * r);
		VERTEX += vec3(0.0, -0.06, 0.0) + (INV_VIEW_MATRIX[0].xyz * UV.x + INV_VIEW_MATRIX[1].xyz * UV.y) * r;
	} else {
		float r = max(0.008, px * 1.1);
		cov = 0.008 / r;
		VERTEX += normalize(cross(NORMAL, cam - VERTEX)) * UV.x * r;
	}
}
void fragment() {
	if (bulb > 0.5) {
		float d = length(UV);
		ALBEDO = mix(COLOR.rgb, vec3(1.0, 0.9, 0.75), 0.25 * smoothstep(0.5, 0.0, d)) * energy * glint;
		ALPHA = smoothstep(1.0, 0.45, d) * cov;
	} else {
		ALBEDO = vec3(0.012);
		ALPHA = min(cov * 1.2, 1.0);
	}
}
