shader_type spatial;
// Concrete ground of a fuel station: poured panels, oil under the bikes, worn yellow and white paint, dust from the verge.
// UV = (metres right of the centre line, metres along the road), UV2 = (metres out from the verge, metres from the middle).
render_mode specular_schlick_ggx;
#include "res://assets/shaders/road_common.gdshaderinc"
uniform sampler2D asp : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D asp_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 dust : source_color = vec3(0.5, 0.42, 0.35);
uniform float wet : hint_range(0.0, 1.0) = 0.0;
uniform float canopy = 0.0; // light from the tubes of the canopy on the ground at night
uniform vec4 bay = vec4(1.0, 4.4, 7.0, 0.0); // marked bay: from, to, half its length
varying vec3 wp;

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float line(float v, float c, float w, float aa) { return 1.0 - smoothstep(w - aa, w + aa, abs(v - c)); }

void fragment() {
	float d = UV2.x, z = UV2.y, az = abs(z);
	vec2 aa = max(fwidth(UV2), vec2(0.001));
	vec3 nA = texture(noise_tex, wp.xz * 0.031).rgb, nB = texture(noise_tex, wp.xz * 0.21 + 0.3).rgb, nC = texture(noise_tex, wp.xz * 1.1).rgb;
	vec4 st = texture(asp, wp.xz * 0.45);
	vec3 col = vec3(0.27, 0.258, 0.236) * mix(0.80, 1.16, nB.g) * mix(0.86, 1.1, nA.r) * mix(0.62, 1.36, st.a);
	vec2 g = vec2((d + 2.6) / 3.6, z / 4.0), id = floor(g), e = (0.5 - abs(fract(g) - 0.5)) * vec2(3.6, 4.0);
	col *= mix(0.88, 1.08, hash1(id.x * 3.7 + id.y * 11.3));
	float joint = 1.0 - smoothstep(0.010, 0.022 + max(aa.x, aa.y), min(e.x, e.y));
	col *= 1.0 - 0.55 * joint * (1.0 - smoothstep(0.05, 0.35, max(aa.x, aa.y)));
	// years of oil where engines stand, and dark lines where wheels pass
	float stand = exp(-pow((d - 2.9) / 1.5, 2.0)) * (1.0 - smoothstep(5.0, 11.0, az));
	float oil = smoothstep(0.50, 0.66, nB.r * 0.6 + nC.b * 0.25 + stand * 0.16) * stand;
	float lanes = exp(-pow((d - 2.9 * (1.0 - smoothstep(10.0, 32.0, az)) + 1.2 * smoothstep(20.0, 33.0, az)) / 1.0, 2.0));
	col *= 1.0 - 0.60 * oil - 0.20 * lanes * mix(0.6, 1.2, nB.b);
	float rough = mix(0.88, 0.45, oil);
	// paint: the bay in yellow, arrows in and out in white
	float worn = smoothstep(0.34, 0.50, nC.g * 0.55 + nB.b * 0.45 - lanes * 0.07);
	float mark = max(max(line(d, bay.x, 0.06, aa.x), line(d, bay.y, 0.06, aa.x)) * step(az, bay.z + 0.06),
			line(az, bay.z, 0.06, aa.y) * step(bay.x, d) * step(d, bay.y));
	float hatch = step(bay.y + 0.02, d) * step(d, bay.y + 0.30) * step(az, bay.z) * smoothstep(0.45, 0.55, abs(fract((z + d) / 0.9) - 0.5) * 2.0);
	col = mix(col, vec3(0.60, 0.36, 0.03) * mix(0.8, 1.1, nB.g), max(mark, hatch) * worn * 0.9);
	vec2 q = vec2(d - 2.0, abs(az - 17.0) < 3.0 ? z - 17.0 * sign(z) : 99.0); // points with the race
	float head = step(-0.1, q.y) * step(abs(q.x), 0.62 * (1.0 - q.y / 1.25)) * step(q.y, 1.25);
	float shaft = step(abs(q.x), 0.13) * step(-1.5, q.y) * step(q.y, 0.0);
	col = mix(col, vec3(0.60, 0.59, 0.55), max(head, shaft) * worn * 0.8);
	// soil blown and carried in from the verge and along the wall
	float rim = max(smoothstep(24.0, 33.0, az + nB.r * 5.0), max(smoothstep(13.0, 17.5, d + nB.g * 3.0), 1.0 - smoothstep(-2.6, 0.6, d + nB.b * 1.4) ));
	col = mix(col, dust * mix(0.7, 1.1, nC.r), clamp(rim * mix(0.25, 1.05, nB.r) + smoothstep(0.60, 0.8, nA.g * 0.6 + nC.g * 0.4) * 0.4, 0.0, 0.85));

	float damp = wet * smoothstep(0.30, 0.62, nA.b * 0.5 + nB.g * 0.5 + wet * 0.15);
	col *= 1.0 - 0.45 * damp;
	rough = mix(rough, 0.22, damp);
	ALBEDO = clamp(col, vec3(0.0), vec3(0.7));
	ROUGHNESS = rough;
	SPECULAR = mix(0.25, 0.5, max(damp, oil));
	vec3 n = unpack_n(texture(asp_n, wp.xz * 0.45));
	NORMAL_MAP = vec3(n.xy * 0.22 * (1.0 - damp * 0.6) + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 1.0;
	vec2 c = vec2(max(abs(d - 5.4) - 3.0, 0.0), max(az - 5.0, 0.0));
	EMISSION = ALBEDO * (lamp_col * lamp_pool(UV) * lamp_energy + vec3(1.0, 0.98, 0.90) * canopy / pow(1.0 + dot(c, c) * 0.045, 2.0));
}
