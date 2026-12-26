shader_type spatial;
// Small Indian vehicles: everything baked into one set of pictures. The paint is white in them; surf.r says how much of
// it shows (dust, chips and all that is not painted take it away), surf.g is roughness, surf.b metal.
uniform sampler2D color_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D surf_tex : hint_default_black, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec3 body : source_color = vec3(0.7);
uniform vec3 roof : source_color = vec3(0.7);
uniform float roof_from = 9.0;     // metres above the road; the roof has its own colour from there up
uniform float flake = 0.0;         // metal in the paint
varying float high;

void vertex() {
	high = VERTEX.y;
}

void fragment() {
	vec3 s = texture(surf_tex, UV).rgb;
	ALBEDO = texture(color_tex, UV).rgb * mix(vec3(1.0), high > roof_from ? roof : body, s.r);
	ROUGHNESS = s.g;
	METALLIC = max(s.b, s.r * flake);
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	CLEARCOAT = s.r * 0.8;
	CLEARCOAT_ROUGHNESS = 0.06;
}
