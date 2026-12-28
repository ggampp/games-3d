shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// O facho do farol na névoa e na chuva. UV.y vai do farol à ponta.
uniform vec3 cor : source_color = vec3(1.0, 0.86, 0.62);
uniform float forca = 0.16;

void fragment() {
	float beira = abs(dot(normalize(NORMAL), VIEW));
	ALBEDO = cor;
	ALPHA = forca * beira * beira * pow(1.0 - UV.y, 1.7) * smoothstep(0.0, 0.03, UV.y);
}
