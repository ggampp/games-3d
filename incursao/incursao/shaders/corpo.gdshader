shader_type spatial;
render_mode ambient_light_disabled;
#include "res://shaders/ambiente.gdshaderinc"
// Pele e roupa dos personagens, com a mesma luz ambiente da mata. Com a do céu aberto, que
// é quase branca, o corpo parecia aceso no meio das folhas.
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D bump : hint_normal, filter_linear_mipmap;
uniform float tone = 0.69; // as texturas já vêm com luz pintada: sem isto, estouram ao sol
uniform float wash = 0.18; // tira cor: o tecido dos modelos é mais alaranjado que o chão e as folhas
global uniform float molhado; // chuva na roupa, de 0 a 1
varying float high; // altura acima dos pés
instance uniform float civil = 0.0; // 1 apaga a braçadeira vermelha dos inimigos
instance uniform float soaked = 0.0; // roupa molhada até esta altura, em metros

varying vec4 nevoa_aqui;

void vertex() {
	high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).y;
	nevoa_aqui = mata_nevoa((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD);
}

void fragment() {
	vec3 c = texture(skin, UV).rgb;
	float red = civil * smoothstep(4.0, 6.0, c.r / (max(c.g, c.b) + 0.004)) * smoothstep(0.015, 0.03, c.r); // a pele tem verde e azul; a braçadeira, não
	c = mix(c, vec3(0.075, 0.066, 0.058) * (0.6 + 2.0 * c.r), red);
	c = mix(c, vec3(dot(c, vec3(0.3, 0.59, 0.11))) * vec3(0.98, 1.0, 0.93), wash) * tone;
	float damp = soaked > 0.0 ? 1.0 - smoothstep(soaked - 0.10, soaked + 0.02, high) : 0.0;
	float cima = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	damp = max(damp, molhado * (0.25 + 0.35 * smoothstep(-0.2, 0.7, cima))); // a chuva pega mais nos ombros e no chapéu
	c *= 1.0 - 0.45 * damp;
	ALBEDO = c;
	NORMAL_MAP = texture(bump, UV).rgb;
	ROUGHNESS = mix(0.92, 0.45, damp);
	SPECULAR = mix(0.22, 0.45, damp);
	// perto do chão, o mato em volta tapa parte da claridade
	float open = mix(0.55, 1.0, smoothstep(0.0, 1.1, high));
	EMISSION = mata_ambiente(c, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y) * open * (1.0 + 0.25 * molhado);
	FOG = nevoa_aqui;
}
