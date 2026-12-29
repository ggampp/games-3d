shader_type canvas_item;
// A mata atrás do menu de pausa: desfocada, mais escura nas bordas.
uniform sampler2D tela : hint_screen_texture, repeat_disable, filter_linear_mipmap;

void fragment() {
	vec2 p = SCREEN_PIXEL_SIZE * 5.0;
	vec3 c = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.7854;
		c += textureLod(tela, SCREEN_UV + vec2(cos(a), sin(a)) * p * (i % 2 == 0 ? 1.0 : 2.0), 2.0).rgb;
	}
	c *= 0.125;
	float far = length((SCREEN_UV - 0.5) * vec2(1.25, 1.0));
	COLOR = vec4(mix(c * vec3(0.52, 0.60, 0.50), vec3(0.012, 0.03, 0.016), smoothstep(0.05, 0.75, far) * 0.8), 1.0);
}
