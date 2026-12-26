shader_type sky;
#include "res://assets/shaders/fx_horizon.gdshaderinc"
uniform sampler2D panorama : filter_linear, repeat_enable, hint_default_black;
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform float energy = 1.0;
uniform float yaw = 0.0;
uniform float reflect_clamp = 12.0; // the directional light supplies the sun itself
uniform vec3 balance = vec3(1.0);
uniform float sky_cap = 1000.0; // brightest the picture may be: hides a photographed sun that stands elsewhere than ours
uniform float dawn = 0.0; // pale gold haze low in the sky and a glow round our own sun
uniform float dawn_thin = 1.0; // how soon the haze thins out with height
uniform vec3 dawn_haze = vec3(0.5); // linear
uniform vec3 dawn_glow = vec3(0.5); // linear
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
vec3 pano(vec3 d) {
	float v = acos(clamp(d.y, -1.0, 1.0)) / PI;
	vec3 c = min(textureLod(panorama, vec2(atan(d.x, -d.z) / TAU + 0.5 - yaw / TAU, v), 0.0).rgb * energy, vec3(sky_cap)) * balance;
	if (dawn > 0.0) {
		float near = pow(max(dot(normalize(d.xz + 1e-5), normalize(sun_dir.xz + 1e-5)), 0.0), 3.0);
		c = mix(c, dawn_haze * mix(vec3(0.62, 0.74, 0.86), vec3(1.0), near), exp(-max(d.y, 0.0) * mix(9.0, 5.0, near) * dawn_thin) * dawn * mix(0.72, 0.92, near));
	}
	return c;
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
	if (dawn > 0.0) {
		float mu = max(dot(d, sun_dir), 0.0);
		c += dawn_glow * dawn * (pow(mu, 9.0) * 0.34 + pow(mu, 90.0) * 0.9);
		if (!AT_CUBEMAP_PASS) c += dawn_glow * dawn * (pow(mu, 1500.0) * 2.5 + pow(mu, 25000.0) * 25.0); // a small sun that melts into its glare
	}
	COLOR = fx_land(c, hs, d, noise_tex, AT_CUBEMAP_PASS);
}
