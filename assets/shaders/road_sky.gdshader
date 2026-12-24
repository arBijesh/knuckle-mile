shader_type sky;
// Default sky, used until a graphics preset swaps in its own. No TIME, so radiance bakes once.

uniform vec3 top : source_color;
uniform vec3 mid : source_color;
uniform vec3 horizon : source_color;
uniform vec3 cloud_col : source_color;
uniform vec3 ridge_col : source_color;
uniform vec3 glow_col : source_color;
uniform vec3 sun_dir = vec3(0.0, 0.3, -1.0);
uniform float cloud_cover = 0.4;
uniform float ridge_height = 0.04;
uniform float ridge_mesa = 0.0;
uniform float stars = 0.0;
uniform float sun_size = 0.012;
uniform float night = 0.0;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float cloud_n(vec2 uv) {
	return texture(noise_tex, uv * 0.045).r * 0.56 + texture(noise_tex, uv * 0.13 + 0.21).r * 0.26 + texture(noise_tex, uv * 0.39).r * 0.12 + texture(noise_tex, uv * 1.1).r * 0.06;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 sd = normalize(sun_dir);
	float y = max(d.y, 0.0);
	vec3 col = mix(horizon, mid, smoothstep(0.0, 0.22, y));
	col = mix(col, top, smoothstep(0.08, 0.8, y));
	float c = max(dot(d, sd), 0.0);
	col += glow_col * (pow(c, 6.0) * 0.12 + pow(c, 60.0) * 0.40) * mix(1.0, 0.25, night);

	if (stars > 0.0 && d.y > 0.02) {
		vec2 g = vec2(atan(d.x, d.z) * 90.0 * sqrt(1.0 - y * y * 0.8), d.y * 110.0);
		vec2 cell = floor(g);
		float h = hash(cell);
		float r = length(fract(g) - 0.5 - (vec2(hash(cell + 3.1), hash(cell + 7.7)) - 0.5) * 0.6);
		col += vec3(0.85, 0.9, 1.0) * step(0.95, h) * smoothstep(0.10, 0.0, r) * stars * smoothstep(0.02, 0.3, y);
	}
	float disc = smoothstep(cos(sun_size * 1.2), cos(sun_size), c);

	if (d.y > 0.004) {
		vec2 uv = d.xz / (d.y + 0.10);
		float n = cloud_n(uv);
		// a second tap towards the sun gives the clouds a lit and a shaded side
		float nl = cloud_n(uv + normalize(sd.xz + 0.0001) * 0.35);
		float th = mix(0.72, 0.30, cloud_cover);
		float cl = smoothstep(th, th + 0.17, n);
		float lit = clamp(0.55 + (n - nl) * 3.2, 0.0, 1.0);
		float thick = smoothstep(th + 0.05, th + 0.35, n);
		vec3 shade = mix(cloud_col, mid, 0.55) * 0.72;
		vec3 cc = mix(shade, cloud_col * 1.10, clamp(lit - thick * 0.25, 0.0, 1.0));
		cc += glow_col * pow(c, 10.0) * 0.45 * (1.0 - thick) * (1.0 - night);
		float a = cl * smoothstep(0.004, 0.16, d.y) * 0.92;
		col = mix(col, cc, a);
		disc *= 1.0 - a * 0.9;
	}
	col += mix(vec3(1.0, 0.92, 0.80) * 14.0, vec3(0.8, 0.88, 1.0) * 1.4, night) * disc;

	float az = atan(d.x, -d.z) / 6.2831853;
	for (int i = 0; i < 2; i++) {
		float f = float(i);
		float n = texture(noise_tex, vec2(az * (2.0 + f), 0.17 + f * 0.31)).r * 0.68 + texture(noise_tex, vec2(az * (9.0 + f * 3.0), 0.63 + f * 0.2)).r * 0.24 + texture(noise_tex, vec2(az * 41.0, 0.4)).r * 0.08;
		float mesa_h = 0.25 + smoothstep(0.44, 0.51, n) * 0.33 + smoothstep(0.54, 0.59, n) * 0.28 + (n - 0.5) * 0.4;
		float rh = mix(n, mesa_h, ridge_mesa) * ridge_height * (1.5 - f * 0.6);
		float e = smoothstep(rh + 0.0010, rh - 0.0010, d.y);
		vec3 rc = mix(ridge_col, horizon, mix(0.58, 0.34, f));
		rc = mix(rc, horizon, 0.4 * (1.0 - clamp(d.y / max(rh, 0.001), 0.0, 1.0)));
		col = mix(col, rc, e);
	}
	COLOR = col;
}
