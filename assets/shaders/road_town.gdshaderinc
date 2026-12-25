// Shared by Ironside's walls and panes: street lamp light on fronts, painted rooms with depth, the street in the glass.
#include "res://assets/shaders/road_common.gdshaderinc"

// Light of the lamps before and after a spot; others are too far to matter. ins = (road distance, side, seed),
// p = metres in the building's own axes, gap = metres from the pavement edge to the plane z = 0.
vec3 lamps(vec3 ins, vec3 p, vec3 n, float gap) {
	if (lamp_every <= 0.0) return vec3(0.0);
	float along = ins.x - ins.y * p.x, k0 = floor(along / lamp_every), sum = 0.0;
	for (float i = 0.0; i <= 1.0; i += 1.0) {
		float k = k0 + i, side = mod(k, 2.0) < 0.5 ? 1.0 : -1.0;
		float across = gap + (side == ins.y ? 2.2 : 2.0 * lamp_x - 2.2);
		vec3 d = vec3(-ins.y * (k * lamp_every - along), 7.9 - p.y, across - p.z);
		float r2 = dot(d, d);
		// lamp heads throw little light upwards
		sum += max(dot(n, d) / sqrt(r2), 0.0) / (r2 + 6.0) * smoothstep(-5.0, 2.0, d.y);
	}
	return lamp_col * sum * 17.0 * lamp_energy;
}

// Where a look through the pane ends in a painted room. at = metres right, up and into the room; v = the way in, same axes.
// Returns the picture coordinate, and the depth reached. The pictures were taken cam metres in front of the opening.
vec3 room_at(vec3 at, vec3 v, vec3 size, float cam) {
	v = vec3(abs(v.x) < 0.001 ? 0.001 : v.x, abs(v.y) < 0.001 ? 0.001 : v.y, max(v.z, 0.02));
	vec3 t = vec3(((v.x > 0.0 ? size.x : 0.0) - at.x) / v.x, ((v.y > 0.0 ? size.y : 0.0) - at.y) / v.y, (size.z - at.z) / v.z);
	vec3 p = at + v * max(min(t.x, min(t.y, t.z)), 0.0);
	vec2 q = (p.xy - size.xy * 0.5) * cam / (cam + p.z) / size.xy;
	return vec3(0.5 + q.x, 0.5 - q.y, p.z);
}

// The far side of the street and the lamps as a dark pane shows them. p, r = spot and mirrored look in the building's axes.
vec3 street_mirror(vec3 ins, vec3 p, vec3 r, float gap) {
	float across = 2.0 * (gap + lamp_x), t = (across - p.z) / max(r.z, 0.04);
	vec2 q = p.xy + r.xy * t; // on the walls opposite
	q += (texture(noise_tex, p.xy * 0.09).rg - 0.5) * vec2(0.05, 0.03) * t; // old glass is never flat
	float roof = 8.0 + 7.0 * hash1(floor(q.x / 17.0) + floor(ins.z * 91.0));
	vec2 w = vec2(q.x / 2.4, q.y / 3.3), f = abs(fract(w) - 0.5);
	float lit = step(0.72, hash2(floor(w) + 5.0).x) * smoothstep(0.30, 0.22, f.x) * smoothstep(0.34, 0.26, f.y);
	vec3 c = mix(vec3(0.022, 0.017, 0.013) * (0.3 + 1.4 * texture(noise_tex, q * 0.04).g), vec3(1.0, 0.72, 0.42) * 0.7, lit) * smoothstep(roof, roof - 0.6, q.y) * smoothstep(90.0, 25.0, t);
	float along = ins.x - ins.y * p.x, k0 = floor(along / lamp_every);
	for (float i = 0.0; i <= 1.0; i += 1.0) {
		float k = k0 + i, side = mod(k, 2.0) < 0.5 ? 1.0 : -1.0;
		vec3 d = vec3(-ins.y * (k * lamp_every - along), 7.9 - p.y, gap + (side == ins.y ? 2.2 : 2.0 * lamp_x - 2.2) - p.z);
		float near = max(dot(d, r), 0.0);
		vec3 miss = d - r * near;
		c += lamp_col * 14.0 * exp(-dot(miss, miss) * 7.0) + lamp_col * 0.12 * exp(-dot(miss, miss) * 0.35);
	}
	return c;
}

// One digit per shop: 0 to 7 the open trade, 8 shuttered, 9 dark for the night.
float shop_state(float packed, float unit) { return floor(mod(packed / pow(10.0, unit) + 0.001, 10.0)); }
// (state, trade) of a shop; a closed one still has its name over the door, but not that of an open neighbour.
vec2 shop_kind(vec4 ins, float unit) {
	float state = shop_state(ins.a, unit), t = floor(hash1(floor(ins.z * 577.0)) * 7.99);
	if (state < 7.5) return vec2(state);
	t = mod(t + unit * 3.0, 8.0);
	for (int i = 0; i < 6; i++) if (shop_state(ins.a, mod(float(i), 3.0)) == t) t = mod(t + 1.0, 8.0);
	return vec2(state, t);
}
