shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, cull_disabled, shadows_disabled, fog_disabled;
// Camera-facing lamp glow. A tiny pull towards the camera avoids clipping into the housing.
uniform vec3 glow_color : source_color = vec3(1.0, 0.92, 0.8);
instance uniform float lamp_on = 1.0;
uniform float energy = 1.6;
uniform float directional = 1.0; // 1 = brightest when looking into the lamp's -Z
varying float facing;
void vertex() {
	vec3 c = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 to = CAMERA_POSITION_WORLD - c;
	float d = length(to);
	vec3 fwd = -normalize(MODEL_MATRIX[2].xyz);
	facing = mix(1.0, pow(max(dot(fwd, to / d), 0.0), 3.0), directional);
	float grow = clamp(d * 0.022, 0.6, 3.0) * length(MODEL_MATRIX[0].xyz);
	vec4 vp = VIEW_MATRIX * vec4(c + to / d * 0.18, 1.0);
	vp.xy += VERTEX.xy * grow;
	POSITION = PROJECTION_MATRIX * vp;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float g = exp(-r * r * 60.0) * 2.5 + exp(-r * 5.5) * 0.35 + exp(-abs(p.y) * 60.0 - abs(p.x) * 5.0) * 0.12;
	ALBEDO = glow_color * energy * lamp_on * facing * max(g - 0.004, 0.0) * smoothstep(1.0, 0.6, r);
}
