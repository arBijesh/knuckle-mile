shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, diffuse_lambert_wrap, specular_disabled, skip_vertex_transform;
// Lit, soft-edged puffs for smoke, dust and spray.
uniform sampler2D atlas : filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float opacity = 0.5;
uniform float fade_in = 0.06;
uniform float soft_m = 0.5;
varying flat vec4 inst;
varying vec4 col;
varying vec2 rot;
void vertex() {
	inst = INSTANCE_CUSTOM;
	col = COLOR;
	float c = cos(inst.z), s = sin(inst.z);
	rot = vec2(c, s);
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec2 q = VERTEX.xy * inst.w * 2.0;
	vec3 vp = (VIEW_MATRIX * vec4(centre, 1.0)).xyz;
	vp.xy += vec2(q.x * c - q.y * s, q.x * s + q.y * c);
	VERTEX = vp;
	NORMAL = vec3(0.0, 0.0, 1.0);
	POSITION = PROJECTION_MATRIX * vec4(vp, 1.0);
	float k = floor(inst.y * 15.99);
	UV = (UV + vec2(mod(k, 4.0), floor(k / 4.0))) * 0.25;
}
void fragment() {
	vec4 t = texture(atlas, UV);
	vec2 n = t.rg * 2.0 - 1.0;
	n = vec2(n.x * rot.x - n.y * rot.y, n.x * rot.y + n.y * rot.x);
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	float soft = clamp((v.z / v.w * -1.0 + VERTEX.z) / soft_m, 0.0, 1.0);
	float near = smoothstep(0.4, 2.2, -VERTEX.z); // never fill the screen
	float age = inst.x;
	// Thins from the edges as it ages instead of fading like a flat card.
	float a = smoothstep(age * 0.75, age * 0.75 + 0.45, t.a) * t.a;
	ALPHA = clamp(a * opacity * col.a * smoothstep(0.0, fade_in, age) * pow(1.0 - age, 1.4) * soft * near, 0.0, 1.0);
	ALBEDO = col.rgb;
	NORMAL = normalize(vec3(n * 0.8, 1.0));
	BACKLIGHT = vec3(0.35) * col.rgb;
	ROUGHNESS = 1.0;
}
