shader_type spatial;
// Lamp lens: dark ribbed plastic when off, HDR core with natural falloff when on.
uniform vec3 lens_color : source_color = vec3(1.0, 0.95, 0.88);
uniform float ribs = 0.0;
instance uniform float lamp_on = 1.0; // 0 off, 1 on, 2+ e.g. braking
uniform float energy = 12.0;
varying vec3 op;
void vertex() { op = VERTEX; }
void fragment() {
	float nv = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float r = ribs > 0.0 ? 0.65 + 0.35 * sin(op.x * ribs) * sin(op.y * ribs) : 1.0;
	ALBEDO = lens_color * 0.22;
	ROUGHNESS = 0.08; SPECULAR = 0.6; CLEARCOAT = 0.6; CLEARCOAT_ROUGHNESS = 0.03;
	EMISSION = lens_color * energy * lamp_on * r * mix(0.25, 1.0, pow(nv, 1.5));
}
