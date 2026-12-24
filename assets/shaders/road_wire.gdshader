shader_type spatial;
// Overhead cable as a camera-facing ribbon, at least a pixel wide and faded to match its true width.
render_mode cull_disabled, shadows_disabled, specular_disabled;
uniform float radius = 0.011;
varying float cov;
void vertex() {
	// NORMAL holds the cable direction, UV.x the side
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 cam = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 side = normalize(cross(NORMAL, cam - w));
	float px = length(cam - w) / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y); // half a pixel in metres
	float r = max(radius, px * 1.1);
	cov = radius / r;
	w += side * UV.x * r;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	NORMAL = normalize(cam - w);
}
void fragment() {
	ALBEDO = vec3(0.018);
	ROUGHNESS = 0.9;
	ALPHA = clamp(cov * 1.25, 0.0, 1.0);
}
