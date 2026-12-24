shader_type sky;
#include "res://assets/shaders/fx_horizon.gdshaderinc"
uniform sampler2D panorama : filter_linear, repeat_enable, hint_default_black;
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform float energy = 1.0;
uniform float yaw = 0.0;
uniform float reflect_clamp = 12.0; // the directional light supplies the sun itself
uniform vec3 balance = vec3(1.0);
vec3 pano(vec3 d) {
	float v = acos(clamp(d.y, -1.0, 1.0)) / PI;
	return textureLod(panorama, vec2(atan(d.x, -d.z) / TAU + 0.5 - yaw / TAU, v), 0.0).rgb * energy * balance;
}
void sky() {
	vec3 d = EYEDIR;
	vec3 c = pano(normalize(vec3(d.x, max(d.y, 0.004), d.z)));
	if (AT_CUBEMAP_PASS) c = min(c, vec3(reflect_clamp));
	// Haze takes the sky's average colour near this bearing; single samples would smear into vertical bars.
	vec3 hs = vec3(0.0);
	if (d.y < 0.25) {
		float az = atan(d.x, -d.z);
		for (int i = -3; i <= 3; i++) {
			float a = az + float(i) * 0.16;
			hs += min(pano(normalize(vec3(sin(a), 0.07 + 0.03 * float(i & 1), -cos(a)))), vec3(reflect_clamp * 0.35)) / 7.0;
		}
	}
	COLOR = fx_land(c, hs, d, noise_tex, AT_CUBEMAP_PASS);
}
