shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, ambient_light_disabled;
#include "res://shaders/ambiente.gdshaderinc"
// Marca fresca de pneu: gomos em espinha de peixe, terra úmida virada e a borda espremida.
// UV.x atravessa a faixa, UV.y anda por ela, em metros; COLOR.a é o peso da roda e
// COLOR.r cai a zero onde ela arrasta: os gomos se apagam e fica um rasgo de terra revirada.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	float lado = abs(UV.x - 0.5) * 2.0;
	float gomo = fract(UV.y * 8.5 + lado * 0.75);
	float garra = smoothstep(0.10, 0.26, gomo) * smoothstep(0.66, 0.50, gomo) * smoothstep(0.10, 0.22, lado);
	float miudo = texture(noise_tex, wpos.xz * 1.3).r;
	float some = texture(noise_tex, wpos.xz * 0.23).r;
	float beira = smoothstep(1.0, 0.80, lado);
	float perto = 1.0 - smoothstep(4.0, 13.0, distance(wpos, CAMERA_POSITION_WORLD)); // de longe os gomos viram tom só
	garra = mix(0.45, garra, perto);
	float rasgo = 1.0 - COLOR.r;
	float fio = texture(noise_tex, vec2(UV.x * 0.55, UV.y * 0.045)).r; // riscos ao comprido
	garra = mix(garra, 0.55 + 0.75 * (fio - 0.35), rasgo);
	vec3 barro = mix(vec3(0.130, 0.082, 0.047), vec3(0.052, 0.033, 0.020), garra) * (0.75 + 0.5 * miudo);
	barro = mix(barro, vec3(0.175, 0.112, 0.064), smoothstep(0.70, 0.92, lado) * 0.6);
	ALBEDO = barro;
	ALPHA = COLOR.a * beira * (0.34 + 0.38 * garra + 0.22 * rasgo) * smoothstep(0.18, 0.42, some + 0.16 * miudo + 0.3 * rasgo);
	ROUGHNESS = mix(0.75, 0.40, garra);
	SPECULAR = 0.35;
	EMISSION = mata_ambiente(ALBEDO, 0.9);
	FOG = mata_nevoa(wpos - CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD);
}
