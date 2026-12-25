shader_type spatial;
// Light from an open shop on the pavement. A flat card just above it; COLOR = the shop's light, UV = across and outwards.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float wide = 0.30 + 0.16 * UV.y, soft = 0.07 + 0.22 * UV.y;
	float a = smoothstep(wide + soft, wide - soft, abs(UV.x - 0.5)) * pow(1.0 - UV.y, 1.6) * smoothstep(0.0, 0.04, UV.y);
	ALBEDO = COLOR.rgb * a * mix(0.55, 1.2, texture(noise_tex, wpos.xz * 0.45).r);
}
