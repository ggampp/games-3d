shader_type spatial;
render_mode skip_vertex_transform, cull_disabled, diffuse_lambert_wrap, specular_disabled, ambient_light_disabled;
#include "res://shaders/ambiente.gdshaderinc"
#include "res://shaders/vento.gdshaderinc"
// Gramado que acompanha a câmera: as touceiras dão a volta em um quadrado de lado `tile`.
// UV.y = altura na folha (0 raiz, 1 ponta). Não nasce em trilha, acampamento nem rio (path_mask).
uniform sampler2D path_mask : filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D relevo : filter_linear, repeat_disable, hint_default_black; // alturas, um ponto por metro
uniform sampler2D trilha : filter_linear, repeat_disable, hint_default_black; // sulcos e buracos da trilha, com 25 cm de detalhe
uniform vec2 map_min = vec2(-90.0, -130.0);
uniform vec2 map_size = vec2(180.0, 260.0);
uniform vec2 center;
uniform float tile = 30.0;
uniform vec3 baixo = vec3(0.030, 0.050, 0.014); // cor na raiz, na ponta e do capim seco
uniform vec3 alto = vec3(0.115, 0.185, 0.040);
uniform vec3 seco = vec3(0.215, 0.235, 0.065);
uniform float altura = 1.0;
uniform float cobre = 1.0; // quanto do chão tem capim: debaixo de copa fechada, só manchas
varying vec3 tone;
varying float alto_da_folha;

varying vec4 nevoa_aqui;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec2 p = root.xz + floor((center - root.xz) / tile + 0.5) * tile;
	vec4 chao = textureLod(path_mask, (p - map_min) / map_size, 0.0); // R terra batida, A rocha
	float path = max(max(chao.r, chao.a * 0.9), textureLod(trilha, (p - map_min) / map_size, 0.0).r);
	float n1 = textureLod(noise_tex, p * 0.035, 0.0).r;
	float n2 = textureLod(noise_tex, p * 0.21 + 0.3, 0.0).r;
	vec2 away = abs(p - center) * 2.0 / tile;
	float grow = (1.0 - smoothstep(0.10, 0.42, path + (n2 - 0.5) * 0.3)) * (1.0 - smoothstep(0.72, 1.0, max(away.x, away.y)));
	grow *= 0.55 + 0.9 * n2;
	grow *= altura * smoothstep(0.60 - cobre * 0.55, 0.68 - cobre * 0.55, n1);
	// touceiras vizinhas formam matas: dividem a altura e caem para o mesmo lado; sem isto, parece grama de golfe
	vec2 mata = floor(p / 1.3 + (vec2(n2, n1) - 0.5) * 2.2);
	vec2 sorte = fract(sin(vec2(dot(mata, vec2(12.9, 78.2)), dot(mata, vec2(39.3, 11.1)))) * 43758.5);
	grow *= 0.72 + 0.56 * sorte.x;
	vec3 v = mat3(MODEL_MATRIX) * VERTEX * grow;
	float curva = UV.y * UV.y * grow;
	float ritmo = fract(COLOR.r * 0.6 + COLOR.g + sorte.y);
	vec2 cai = vec2(cos(sorte.y * 6.283), sin(sorte.y * 6.283)) * 0.10 + vento_em(p, ritmo) * 0.125;
	vec3 passo = pisado_em(p, 1.7); // deita em volta de quem passou, e demora mais que o mato a levantar
	cai += passo.xy * 0.42;
	v.xz += cai * curva;
	v.y *= 1.0 - 0.72 * passo.z;
	v.y -= min(dot(cai, cai) * curva * 1.1, v.y * 0.6); // a folha não estica: quem deita, baixa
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
