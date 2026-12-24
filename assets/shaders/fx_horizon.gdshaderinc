// Distant hills and sunlit ground under a sky, so no venue ends in an empty line and
// undersides receive bounce light from ground that is really lit by the same sun.
uniform vec3 ground_radiance = vec3(0.2); // linear, computed from sun, sky and ground albedo
uniform vec3 road_radiance = vec3(0.1);   // straight down: tarmac under the vehicle
uniform vec3 ridge_radiance = vec3(0.2);  // linear
uniform float view_gain = 1.0; // graduated filter on the visible sky only; lighting is unchanged
uniform float ridge_height = 0.03;        // radians above the horizon
uniform float ridge_mesa : hint_range(0.0, 1.0) = 0.0; // flat-topped rather than rounded
uniform float ridge_haze : hint_range(0.0, 1.0) = 0.6;

float fx_ridge(sampler2D t, float az, float seed, float mesa) {
	float u = az / TAU + seed;
	float h = textureLod(t, vec2(u * 1.0, seed), 0.0).b * 0.62 + textureLod(t, vec2(u * 3.0, seed + 0.3), 0.0).r * 0.28
		+ textureLod(t, vec2(u * 7.0, seed + 0.6), 0.0).r * 0.06;
	float m = smoothstep(0.45, 0.515, h) * 0.55 + smoothstep(0.55, 0.60, h) * 0.45 + h * 0.10;
	return mix(max(h - 0.22, 0.0) * 1.5, m, mesa);
}

vec3 fx_land(vec3 sky, vec3 horizon_sky, vec3 d, sampler2D t, bool cubemap) {
	float el = asin(clamp(d.y, -1.0, 1.0));
	if (el > ridge_height * 1.5 + 0.10) return cubemap ? sky : sky * view_gain;
	float az = atan(d.x, -d.z);
	vec3 c = sky;
	horizon_sky = min(horizon_sky, max(sky * 0.92, horizon_sky * 0.55)); // hills are never brighter than the sky behind
	float aa = cubemap ? 0.02 : 0.0009;
	float far = fx_ridge(t, az, 0.17, ridge_mesa) * ridge_height * 1.25;
	float near = fx_ridge(t, az, 0.61, ridge_mesa * 0.7) * ridge_height * 0.62;
	// Broken light on the slopes; haze thickens towards the foot of each range.
	float tex = textureLod(t, vec2(az * 1.9, el * 9.0), 0.0).r * 0.7 + textureLod(t, vec2(az * 7.0, el * 26.0), 0.0).r * 0.3;
	vec3 far_c = mix(ridge_radiance * mix(0.65, 1.3, tex), horizon_sky, mix(0.90, 0.62, clamp(el / max(far, 1e-4), 0.0, 1.0)) * mix(0.75, 1.0, ridge_haze));
	vec3 near_c = mix(ridge_radiance * mix(0.45, 1.3, tex), horizon_sky, mix(0.85, 0.45, clamp(el / max(near, 1e-4), 0.0, 1.0)) * ridge_haze);
	c = mix(c, far_c, smoothstep(aa, -aa, el - far) * step(0.0001, ridge_height));
	c = mix(c, near_c, smoothstep(aa, -aa, el - near) * step(0.0001, ridge_height));
	vec3 g = mix(horizon_sky * 0.6 + ground_radiance * 0.4, ground_radiance, smoothstep(0.0, 0.22, -el));
	g = mix(g, road_radiance, smoothstep(0.10, 0.55, -el));
	if (!cubemap) c *= mix(1.0, view_gain, smoothstep(-0.01, 0.10, el));
	return mix(c, g, smoothstep(aa, -aa * 2.0, el));
}
