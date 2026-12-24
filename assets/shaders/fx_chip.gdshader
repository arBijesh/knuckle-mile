shader_type spatial;
render_mode cull_disabled;
// Small opaque debris: gravel, plastic, glass beads.
uniform float rough = 0.7;
uniform float metal = 0.0;
varying flat vec4 inst;
void vertex() { inst = INSTANCE_CUSTOM; }
void fragment() {
	ALBEDO = COLOR.rgb * mix(0.7, 1.25, fract(inst.y * 9.7));
	ROUGHNESS = rough; METALLIC = metal;
	if (inst.x > 0.88 && fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.99, 78.23))) * 43758.5) < (inst.x - 0.88) * 8.4) discard;
}
