shader_type spatial;
// Street buildings at night. Light from every street lamp is computed on the wall, so long streets stay lit
// without real lights. INSTANCE_CUSTOM = (road distance modulo two lamp spacings, side, seed, unused).
// Local +Z faces the road; glass surfaces show lit or dark rooms.
render_mode specular_schlick_ggx;
#include "res://assets/shaders/road_common.gdshaderinc"
uniform sampler2D albedo_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D normal_tex : repeat_enable, filter_linear_mipmap_anisotropic, hint_normal;
uniform sampler2D rough_tex : repeat_enable, filter_linear_mipmap, hint_default_white;
uniform vec3 base : source_color = vec3(1.0);
uniform float tinted = 0.0; // 1 = takes the building's own paint colour
uniform float glass = 0.0;
uniform float front = 6.0; // metres from the origin to the front wall
uniform float gap = 4.0; // metres from the pavement edge to the front wall
uniform float lit = 0.46;
varying vec3 lp;
varying vec3 ln;
varying flat vec3 ins;
varying flat vec3 paint;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	ins = INSTANCE_CUSTOM.rgb;
	paint = COLOR.rgb;
}

vec3 lamps(vec3 p, vec3 n) {
	if (lamp_every <= 0.0) return vec3(0.0);
	float along = ins.x - ins.y * p.x, k0 = floor(along / lamp_every), sum = 0.0;
	for (float i = 0.0; i <= 1.0; i += 1.0) { // the lamps before and after this spot; others are too far to matter
		float k = k0 + i, side = mod(k, 2.0) < 0.5 ? 1.0 : -1.0;
		float across = front + gap + (side == ins.y ? 2.2 : 2.0 * lamp_x - 2.2);
		vec3 d = vec3(-ins.y * (k * lamp_every - along), 7.9 - p.y, across - p.z);
		float r2 = dot(d, d);
		// lamp heads throw little light upwards
		sum += max(dot(n, d) / sqrt(r2), 0.0) / (r2 + 6.0) * smoothstep(-5.0, 2.0, d.y);
	}
	return lamp_col * sum * 17.0 * lamp_energy;
}

void fragment() {
	vec3 nB = texture(noise_tex, vec2(lp.x + lp.z, lp.y) * 0.06 + ins.z).rgb;
	vec3 nC = texture(noise_tex, vec2((lp.x + lp.z) * 0.5, lp.y * 0.05) + ins.z).rgb;
	vec3 c = texture(albedo_tex, UV).rgb * base, nt = vec3(0.5, 0.5, 1.0);
	c = mix(c, vec3(dot(c, vec3(0.333))) * paint * 1.7, tinted * 0.8);
	c *= mix(0.72, 1.15, nB.r) * (1.0 - smoothstep(0.50, 0.85, nC.g) * 0.14) * mix(0.55, 1.0, smoothstep(0.0, 1.6, lp.y));
	float rough = 0.8;
	if (VERTEX.z > -45.0) rough = clamp(textureGrad(rough_tex, UV, dFdx(UV), dFdy(UV)).g, 0.35, 1.0);
	vec3 n = normalize(ln);
	vec3 glow = vec3(0.0);
	if (glass > 0.5) {
		vec2 at = vec2(lp.x + lp.z + 60.0, lp.y - 0.75) / 3.0;
		vec2 cell = floor(at), f = fract(at);
		vec2 h = hash2(cell + floor(ins.z * 911.0)), h2 = hash2(cell.yx + floor(ins.z * 377.0) + 7.0);
		float on = step(1.0 - lit * (cell.y < 0.5 ? 1.6 : 1.0), h.x);
		vec3 warm = mix(vec3(1.0, 0.62, 0.30), vec3(1.0, 0.86, 0.66), h.y);
		warm = mix(warm, vec3(0.55, 0.75, 1.0), step(0.88, h2.x));
		// curtains, a brighter ceiling and darker furniture behind the pane
		float curtain = mix(1.0, 0.35 + 0.25 * sin(lp.x * 38.0), step(0.55, h2.y) * smoothstep(0.30, 0.22, abs(f.x - 0.5) < 0.2 ? 1.0 : 0.0));
		float room = mix(0.30, 1.0, smoothstep(0.25, 0.75, f.y)) * mix(0.7, 1.15, texture(noise_tex, at * 0.21 + h).g);
		glow = warm * on * room * curtain * mix(0.35, 1.3, h2.y);
		c = vec3(0.012, 0.014, 0.017);
		rough = 0.09;
	} else {
		if (VERTEX.z > -45.0) nt = textureGrad(normal_tex, UV, dFdx(UV), dFdy(UV)).rgb;
		NORMAL_MAP = nt;
		NORMAL_MAP_DEPTH = 1.0;
	}
	vec3 bump = nt * 2.0 - 1.0;
	vec3 light = lamps(lp, normalize(n + vec3(bump.x, bump.y, 0.0) * 0.5));
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.4;
	EMISSION = c * light + glow;
}
