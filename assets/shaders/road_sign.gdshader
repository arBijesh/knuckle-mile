shader_type spatial;
// Every sign board, wall advert and stone face: one colour sheet and one sheet with slope, roughness and glow.
// COLOR.rgb tints a board (white = as painted). UV2.x = how bright it is lit from inside, 0 for a plain board.
// UV2.y = light from lamps at its foot, for painted boards at night.
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D color_tex : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D surf_tex : hint_default_white, repeat_disable, filter_linear_mipmap_anisotropic;
uniform float relief : hint_range(0.0, 2.0) = 1.0;
uniform float glow = 1.0;
uniform float wet : hint_range(0.0, 1.0) = 0.0;
uniform bool cut = false; // see-through corners and flaked wall paint

void fragment() {
	vec4 c = texture(color_tex, UV);
	vec4 s = texture(surf_tex, UV);
	ALBEDO = c.rgb * COLOR.rgb;
	NORMAL_MAP = vec3(s.xy, 1.0);
	NORMAL_MAP_DEPTH = relief;
	ROUGHNESS = mix(s.z, s.z * 0.45, wet);
	SPECULAR = 0.45;
	EMISSION = c.rgb * (c.rgb * s.a * UV2.x + UV2.y) * glow;
	if (cut) {
		ALPHA = c.a;
		ALPHA_SCISSOR_THRESHOLD = 0.5;
	}
}
