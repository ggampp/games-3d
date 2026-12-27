shader_type spatial;
render_mode skip_vertex_transform, cull_disabled, diffuse_lambert_wrap, specular_disabled, ambient_light_disabled;
#include "res://shaders/ambiente.gdshaderinc"
// Gramado que acompanha a câmera: as touceiras dão a volta em um quadrado de lado `tile`.
// UV.y = altura na folha (0 raiz, 1 ponta). Não nasce em trilha, acampamento nem rio (path_mask).
uniform sampler2D path_mask : filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D relevo : filter_linear, repeat_disable, hint_default_black; // alturas, um ponto por metro
uniform vec2 map_min = vec2(-90.0, -130.0);
uniform vec2 map_size = vec2(180.0, 260.0);
uniform vec2 center;
uniform float tile = 30.0;
uniform vec3 squad[3];
uniform vec3 baixo = vec3(0.030, 0.050, 0.014); // cor na raiz, na ponta e do capim seco
uniform vec3 alto = vec3(0.115, 0.185, 0.040);
uniform vec3 seco = vec3(0.215, 0.235, 0.065);
uniform float altura = 1.0;
varying vec3 tone;
varying float alto_da_folha;

varying vec4 nevoa_aqui;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec2 p = root.xz + floor((center - root.xz) / tile + 0.5) * tile;
	vec4 chao = textureLod(path_mask, (p - map_min) / map_size, 0.0); // R terra batida, A rocha
	float path = max(chao.r, chao.a * 0.9);
	float n1 = textureLod(noise_tex, p * 0.035, 0.0).r;
	float n2 = textureLod(noise_tex, p * 0.21 + 0.3, 0.0).r;
	vec2 away = abs(p - center) * 2.0 / tile;
	float grow = (1.0 - smoothstep(0.10, 0.42, path + (n2 - 0.5) * 0.3)) * (1.0 - smoothstep(0.72, 1.0, max(away.x, away.y)));
	grow *= 0.55 + 0.9 * n2;
	grow *= altura;
	vec3 v = mat3(MODEL_MATRIX) * VERTEX * grow;
	float wind = sin(TIME * 1.5 + p.x * 0.35 + p.y * 0.27) + 0.45 * sin(TIME * 3.7 + p.x * 1.9);
	v.xz += vec2(0.8, 0.5) * wind * 0.035 * UV.y * UV.y * grow;
	for (int i = 0; i < 3; i++) { // deita em volta de quem pisa
		vec2 d = p - squad[i].xz;
		float k = 1.0 - smoothstep(0.25, 0.75, length(d));
		v.xz += normalize(d + vec2(0.001)) * k * 0.22 * UV.y;
		v.y *= 1.0 - 0.65 * k;
	}
	float ground = textureLod(relevo, (p - map_min + 0.5) / (map_size + 1.0), 0.0).r;
	VERTEX = (VIEW_MATRIX * vec4(p.x + v.x, ground + v.y, p.y + v.z, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(v.x * 0.5, 1.0, v.z * 0.5, 0.0)).xyz);
	vec3 high = mix(alto, seco, smoothstep(0.35, 0.65, n1 * 0.6 + COLOR.r * 0.4));
	alto_da_folha = UV.y;
	tone = mix(baixo, high, UV.y) * (0.75 + 0.5 * COLOR.g);
	nevoa_aqui = mata_nevoa(vec3(p.x + v.x, ground + v.y, p.y + v.z) - CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD);
}

void fragment() {
	vec3 c = mata_neve(tone, alto_da_folha, 0.4);
	c *= MOLHA;
	ALBEDO = c;
	BACKLIGHT = c * 0.6;
	ROUGHNESS = 0.8;
	EMISSION = mata_ambiente(c, 0.8) + mata_brilho(0.8, 0.45, alto_da_folha * alto_da_folha * 0.45);
	FOG = nevoa_aqui;
}
