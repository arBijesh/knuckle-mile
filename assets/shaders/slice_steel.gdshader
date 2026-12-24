shader_type spatial;
// Galvanised guard rail: spangle, water streaks, rust from bolts and laps, road film low down.
// UV = (metres along, metres up the section). COLOR.r marks bolt heads.
render_mode cull_disabled, specular_schlick_ggx;
#include "res://assets/shaders/slice_common.gdshaderinc"
uniform float lap = 4.0;
void fragment() {
	vec2 p = UV;
	vec3 a = texture(noise_tex, p * vec2(0.23, 0.31)).rgb;
	vec3 b = texture(noise_tex, vec2(p.x * 0.9, p.y * 0.4) + 0.4).rgb; // runs down the face
	vec3 c = texture(noise_tex, p * 3.1).rgb;
	vec3 m = texture(noise_tex, vec2(p.x * 0.017, 0.3)).rgb;
	float seam = abs(mod(p.x + lap * 0.5, lap) - lap * 0.5);
	float joint = 1.0 - smoothstep(0.0, 0.005, abs(seam - 0.15));
	float near_lap = 1.0 - smoothstep(0.05, 0.5, seam);
	float low = 1.0 - smoothstep(0.0, 0.31, p.y);
	float rust = smoothstep(0.60, 0.74, m.g * 0.55 + c.r * 0.30 + near_lap * 0.17 + smoothstep(0.6, 1.0, low) * 0.12 - 0.05);
	float film = smoothstep(0.30, 0.85, b.r * 0.55 + low * 0.35 + a.b * 0.12) * 0.4;
	vec3 zinc = vec3(0.27, 0.275, 0.28) * mix(0.90, 1.05, m.b);
	vec3 col = mix(zinc, vec3(0.24, 0.21, 0.17), film * 0.45);
	col = mix(col, mix(vec3(0.13, 0.05, 0.022), vec3(0.24, 0.105, 0.045), c.g), rust * 0.85);
	col *= 1.0 - joint * 0.7;
	ALBEDO = col;
	METALLIC = 0.45 * (1.0 - rust) * (1.0 - film * 0.6);
	ROUGHNESS = clamp(0.62 + film * 0.25 + rust * 0.4, 0.0, 1.0);
	AO = COLOR.g;
	AO_LIGHT_AFFECT = 0.5;
}
