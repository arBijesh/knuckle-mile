shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Rubber laid on the road, one MultiMesh for all marks. INSTANCE_CUSTOM: strength, birth time, start alpha, tint.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float now = 0.0;
uniform float life = 45.0;
varying flat vec4 inst;
varying vec3 wp;
void vertex() {
	inst = INSTANCE_CUSTOM;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float x = abs(UV.x * 2.0 - 1.0);
	float edge = smoothstep(1.0, 0.72, x) * mix(0.7, 1.0, smoothstep(0.2, 0.7, x)); // shoulders press harder
	float streak = mix(0.6, 1.0, texture(noise_tex, vec2(UV.x * 0.09 + inst.w, wp.z * 0.02 + wp.x * 0.02)).g);
	float grain = smoothstep(0.25, 0.65, texture(noise_tex, wp.xz * 1.9).g);
	ALBEDO = mix(vec3(0.012), vec3(0.16, 0.12, 0.08), inst.w > 1.5 ? 1.0 : 0.0);
	ROUGHNESS = 0.62; SPECULAR = 0.35;
	ALPHA = inst.x * mix(inst.z, 1.0, UV.y) * edge * streak * mix(0.55, 1.0, grain) * (1.0 - smoothstep(0.7, 1.0, (now - inst.y) / life)) * 0.8;
}
