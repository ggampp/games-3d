shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, fog_disabled;
// Mancha escura sob os pés: prende o corpo ao chão mesmo na sombra da mata.
void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.6 * (1.0 - smoothstep(0.05, 1.0, length(UV - 0.5) * 2.0));
}
