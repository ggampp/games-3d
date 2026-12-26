shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
// Raio de sol: some nas bordas, nas pontas e perto da câmera.
uniform float power = 1.0;
varying float dist;
void vertex() { dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz); }
void fragment() {
	float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.5);
	float ends = smoothstep(0.0, 0.25, UV.y * 2.0) * smoothstep(1.0, 0.6, UV.y * 2.0);
	ALBEDO = vec3(1.0, 0.8, 0.45);
	ALPHA = 0.10 * power * edge * ends * smoothstep(5.0, 14.0, dist);
}
