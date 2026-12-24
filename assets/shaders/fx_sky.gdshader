shader_type sky;
#include "res://assets/shaders/fx_horizon.gdshaderinc"
// Fallback sky with layered, sun-lit clouds. LIGHT0 is the sun or moon.
uniform vec3 zenith : source_color = vec3(0.10, 0.24, 0.52);
uniform vec3 horizon : source_color = vec3(0.60, 0.70, 0.80);
uniform vec3 sun_glow : source_color = vec3(1.0, 0.75, 0.5);
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.95, 0.9);
uniform vec3 cloud_dark : source_color = vec3(0.38, 0.42, 0.50);
uniform float energy = 1.0;
uniform vec3 balance = vec3(1.0);
uniform float cover : hint_range(0.0, 1.0) = 0.4;
uniform float cloud_soft = 0.25;
uniform float cloud_scale = 0.10;
uniform float stars = 0.0;
uniform float glow_power = 8.0;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform float sun_disc = 1.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
float dens(vec2 p) {
	float a = texture(noise_tex, p * 0.31).b * 0.55 + texture(noise_tex, p).r * 0.35 + texture(noise_tex, p * 3.1 + 0.37).r * 0.16;
	a += (texture(noise_tex, p * 7.3).r - 0.5) * 0.07;
	return a;
}
void sky() {
	vec3 d = EYEDIR;
	float up = max(d.y, 0.0);
	float mu = max(dot(d, sun_dir), 0.0);
	vec3 c = mix(horizon, zenith, 1.0 - exp(-up * 4.2));
	float low = exp(-up * 6.0);
	c += sun_glow * (pow(mu, glow_power) * 0.55 * mix(0.35, 1.0, low) + pow(mu, 180.0) * 1.2);
	if (stars > 0.0 && !AT_CUBEMAP_PASS) {
		vec3 q = floor(d * 260.0);
		float s = fract(sin(dot(q, vec3(12.99, 78.23, 37.72))) * 43758.5);
		c += vec3(0.8, 0.9, 1.0) * stars * smoothstep(0.9985, 1.0, s) * up;
	}
	if (d.y > 0.01) {
		vec2 p = d.xz / (d.y + 0.09) * cloud_scale;
		float n = dens(p);
		float th = mix(0.86, 0.30, cover);
		float a = smoothstep(th, th + cloud_soft, n);
		if (a > 0.0) {
			vec2 toward = normalize(sun_dir.xz + 1e-4) * 0.035;
			float shade = clamp((n - dens(p + toward)) * 5.0 + 0.55, 0.0, 1.0);
			float thick = smoothstep(th, th + cloud_soft * 2.2, n);
			vec3 cl = mix(cloud_lit, cloud_dark, clamp(thick * 0.85 - shade * 0.45 + 0.1, 0.0, 1.0));
			cl += sun_glow * pow(mu, 12.0) * (1.0 - thick) * 1.2;
			cl = mix(cl, horizon, low * 0.75);
			c = mix(c, cl, a * smoothstep(0.01, 0.09, d.y) * 0.94);
		}
	}
	c *= energy * balance;
	vec3 hs = (horizon + sun_glow * pow(mu, glow_power) * 0.4) * energy;
	if (!AT_CUBEMAP_PASS) c += sun_glow * sun_disc * 60.0 * smoothstep(0.99985, 0.99997, mu);
	COLOR = fx_land(c, hs, d, noise_tex, AT_CUBEMAP_PASS);
}
