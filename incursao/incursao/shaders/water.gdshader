shader_type spatial;
render_mode ambient_light_disabled, cull_disabled;
#include "res://shaders/ambiente.gdshaderinc"
// Rio: branco, preto, claro ou de garimpo (temas/comum/matas.gd). A profundidade vem do mapa `leito` (R = metros / 2, G = perto de pedra ou estaca),
// não da tela: na placa integrada, ler profundidade e cena custaria uma cópia da imagem por quadro.
// O reflexo é desenhado: copas escuras embaixo e céu claro no alto, partidos pelas ondas.
uniform sampler2D leito : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D ondas : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 raso = vec3(0.075, 0.055, 0.026); // cor da água na beira e no meio
uniform vec3 fundo = vec3(0.020, 0.021, 0.011);
uniform float turva = 4.2; // quanto ela esconde o leito
uniform vec4 area = vec4(-90.0, 3.0, 180.0, 14.0); // canto e tamanho do mapa, em x e z
uniform float largo = 0.0; // 1 no rio navegável: ondas maiores e mais céu
uniform vec4 cascos[4]; // barcos perto da câmera: x, z e o rumo da proa; dentro deles não há água
uniform vec2 medidas[4]; // meio comprimento e meia boca
uniform float espelho = 0.0; // 1 na água parada dentro da mata: escura, lisa, e reflete mais as copas
varying vec3 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	if (largo > 0.5) {
		for (int i = 0; i < 4; i++) {
			vec2 v = wpos.xz - cascos[i].xy;
			float u = dot(v, cascos[i].zw) / max(medidas[i].x, 0.01);
			float s = abs(dot(v, vec2(-cascos[i].w, cascos[i].z)));
			if (abs(u) < 1.0 && s < medidas[i].y * (1.0 - pow(max(u, 0.0), 2.2))) discard;
		}
	}
	vec2 bed = texture(leito, (wpos.xz - area.xy) / area.zw).rg;
	float slow = texture(noise_tex, wpos.xz * 0.045 - vec2(TIME * 0.006, 0.0)).r;
	float depth = bed.r * 2.0;
	// a correnteza anda mais no meio do que na beira
	float t = TIME * 0.10;
	vec2 bend = vec2(0.0, slow * 0.9);
	vec3 a = texture(ondas, wpos.xz * vec2(0.16, 0.26) + bend * 0.3 - vec2(t * 0.9, 0.0)).rgb;
	vec3 b = texture(ondas, wpos.xz * vec2(0.42, 0.62) + bend - vec2(t * 2.1, t * 0.2)).rgb;
	vec2 wave = (a.rg - 0.5) * 0.9 + (b.rg - 0.5) * 0.6;
	wave *= 0.35 + 0.65 * smoothstep(0.05, 0.6, depth) + bed.g * 0.8;
#ifdef CHUVA
	wave += mata_pingos(wpos.xz, TIME) * 0.5 * smoothstep(26.0, 8.0, distance(CAMERA_POSITION_WORLD, wpos));
#endif
	wave *= 1.0 - 0.55 * espelho;
	if (largo > 0.5) { // banzeiro: lombadas longas, que somem de longe para não cintilar
		vec3 g = texture(ondas, wpos.xz * vec2(0.034, 0.051) - vec2(TIME * 0.017, TIME * 0.006)).rgb;
		vec3 h = texture(ondas, wpos.zx * vec2(0.071, 0.058) + vec2(TIME * 0.011, -TIME * 0.019)).rgb;
		float longe = distance(CAMERA_POSITION_WORLD, wpos);
		wave = wave * mix(0.26, 0.12, smoothstep(8.0, 70.0, longe)) + ((g.rg - 0.5) * 0.42 + (h.rg - 0.5) * 0.32) * mix(0.8, 0.45, smoothstep(30.0, 160.0, longe));
	}
	vec3 n = normalize(vec3(wave.x * 0.55, 1.0, wave.y * 0.55));
	vec3 view = normalize(CAMERA_POSITION_WORLD - wpos);
	float fres = 0.03 + 0.97 * pow(1.0 - clamp(dot(n, view), 0.0, 1.0), 3.6);
	fres = mix(fres, 0.13 + 0.87 * pow(1.0 - clamp(dot(n, view), 0.0, 1.0), 2.6), espelho);
	vec3 r = reflect(-view, n);
	float crown = texture(noise_tex, vec2(atan(r.x, r.z) * 0.55, r.y * 0.35)).r;
	float open = smoothstep(0.30, 0.75, r.y + (crown - 0.5) * 0.9);
	vec3 sky = mix(vec3(0.045, 0.062, 0.030), vec3(0.62, 0.68, 0.64), open);
	if (largo > 0.5) { // a céu aberto: a faixa da mata embaixo, recortada, e o céu inteiro por cima
		float copa = texture(noise_tex, vec2(atan(r.x, r.z) * 1.9, 0.31)).r * 0.6 + texture(noise_tex, vec2(atan(r.x, r.z) * 6.1, 0.77)).r * 0.4;
		float ceu = smoothstep(-0.10, 0.22, r.y - 0.16 - copa * 0.30);
		vec3 folha = mix(vec3(0.030, 0.045, 0.020), vec3(0.085, 0.115, 0.050), copa);
		sky = mix(folha, mix(vec3(0.60, 0.67, 0.68), vec3(0.34, 0.47, 0.60), smoothstep(0.2, 0.9, r.y)), ceu);
	}

	vec3 silt = mix(raso, fundo, smoothstep(0.1, 0.9, depth));
	silt *= 0.85 + 0.4 * slow;
	float body = 1.0 - exp(-max(depth, 0.0) * turva); // quanto a água esconde o fundo
	// espuma fina: risco na beira e esteira atrás das pedras, sempre rasgada
	float torn = texture(noise_tex, wpos.xz * vec2(0.55, 1.3) - vec2(t * 2.4, 0.0)).r;
	float lace = texture(noise_tex, wpos.xz * vec2(1.7, 2.3) - vec2(t * 3.5, 0.3)).r;
	float rim = (1.0 - smoothstep(0.02, 0.13, depth)) * 0.55 + bed.g * 0.95;
	float foam = smoothstep(0.62, 0.95, rim * 0.75 + (torn * 0.6 + lace * 0.4 - 0.5) * 1.5) * smoothstep(0.0, 0.03, depth + bed.g * 0.1);

	vec3 c = mix(silt, vec3(0.42, 0.41, 0.34), foam * 0.7);
	ALBEDO = c * (1.0 - 0.45 * espelho);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	EMISSION = mata_ambiente(c, 0.8) * (1.0 - fres) + sky * mata_tom * fres * (1.0 - foam);
	ROUGHNESS = mix(0.10, 0.9, foam);
	SPECULAR = 0.5 * (1.0 - foam);
	ALPHA = clamp(max(max(body, fres), foam * 0.85) * smoothstep(0.0, 0.05, depth), 0.0, 1.0);
	FOG = mata_nevoa(wpos - CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD);
}
