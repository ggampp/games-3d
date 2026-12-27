shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled, ambient_light_disabled;
#include "res://shaders/ambiente.gdshaderinc"
// Folhagem com vento. UV.y = quanto a parte balança; COLOR = tom da folha.
uniform vec3 tint : source_color = vec3(0.2, 0.32, 0.08);
uniform vec3 glow : source_color = vec3(0.45, 0.5, 0.1);
uniform float sway = 0.12;
uniform float fixed_shade = -1.0; // tom da copa que está caindo; -1 = sorteado pelo lugar

varying vec4 nevoa_aqui;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float s = sin(TIME * 1.3 + w.x * 0.35 + w.z * 0.27) + 0.4 * sin(TIME * 3.1 + w.x * 1.7);
	VERTEX.xz += vec2(0.8, 0.5) * s * sway * UV.y;
	float shade = 0.75 + 0.5 * fract(sin(dot(MODEL_MATRIX[3].xz, vec2(12.9, 78.2))) * 43758.5);
	COLOR.rgb *= fixed_shade < 0.0 ? shade : fixed_shade;
	nevoa_aqui = mata_nevoa(w - CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD);
}

void fragment() {
	ALBEDO = mata_neve_folha(tint * COLOR.rgb, abs((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y), 0.5);
	ALBEDO *= MOLHA;
	BACKLIGHT = glow * COLOR.rgb * 0.7;
	ROUGHNESS = 0.55;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	float cima = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	EMISSION = mata_ambiente(ALBEDO, cima) + mata_brilho(abs(cima), dot(NORMAL, VIEW), 0.55);
	FOG = nevoa_aqui;
}
