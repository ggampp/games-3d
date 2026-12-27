shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, ambient_light_disabled;
#include "res://shaders/ambiente.gdshaderinc"
// Marca de esteira no barro: garras em relevo a cada palmo, com a borda ainda viva. UV.x atravessa a faixa,
// UV.y anda por ela, em metros.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	float passo = fract(UV.y * 5.2 + 0.35 * texture(noise_tex, wpos.xz * 0.45).g);
	float garra = smoothstep(0.10, 0.24, passo) * smoothstep(0.66, 0.50, passo); // sulco fundo que cada garra deixa
	float some = texture(noise_tex, wpos.xz * 0.19).r;
	float miudo = texture(noise_tex, wpos.xz * 1.3).r;
	float beira = smoothstep(0.0, 0.16, UV.x) * smoothstep(1.0, 0.84, UV.x);
	garra *= smoothstep(0.20, 0.55, texture(noise_tex, wpos.xz * 0.61 + 0.3).r); // onde o barro cedeu, a garra se apaga
	vec3 barro = mix(vec3(0.155, 0.095, 0.050), vec3(0.040, 0.026, 0.016), garra);
	ALBEDO = barro * (0.75 + 0.5 * miudo);
	ALPHA = beira * (0.55 + 0.40 * garra) * smoothstep(0.24, 0.44, some + 0.12 * miudo);
	ROUGHNESS = mix(0.8, 0.42, garra);
	SPECULAR = 0.35;
	EMISSION = mata_ambiente(ALBEDO, 0.9);
	FOG = mata_nevoa(wpos - CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD);
}
