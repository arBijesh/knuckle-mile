// Wet-surface helper for opaque ground shaders. It must run inside the opaque
// shader: screen-space reflections ignore transparent overlays.
// world_n: surface normal in world space. noise_tex: res://assets/shaders/fx_noise.png
// wetness 0 dry, 0.4 damp, 0.7 wet film, 1.0 standing puddles in the low spots.
void fx_apply_wet(inout vec3 albedo, inout float roughness, inout float spec, inout vec3 normal_map,
		inout float normal_depth, vec3 world_pos, vec3 world_n, float height01, float wetness, sampler2D noise_tex) {
	float w = clamp(wetness, 0.0, 1.0);
	float flat_up = smoothstep(0.80, 0.98, world_n.y);
	float low = texture(noise_tex, world_pos.xz * 0.021).b * 0.65 + texture(noise_tex, world_pos.xz * 0.083).r * 0.35;
	float damp = smoothstep(0.0, 0.45, w) * mix(0.75, 1.0, texture(noise_tex, world_pos.xz * 0.17).r);
	// Puddle edge follows the stones, so the waterline breaks up naturally.
	float level = mix(0.0, 0.62, smoothstep(0.35, 1.0, w));
	float puddle = smoothstep(-0.035, 0.05, level - low - height01 * 0.07) * flat_up;
	albedo *= mix(1.0, 0.52, damp);
	roughness = mix(roughness, mix(0.34, 0.24, w), damp);
	roughness = mix(roughness, 0.035, puddle);
	albedo *= mix(1.0, 0.72, puddle);
	spec = mix(spec, 0.35, damp); // water F0 is 0.02 to 0.03
	normal_depth *= mix(1.0, 0.55, damp) * (1.0 - puddle * 0.96);
}
