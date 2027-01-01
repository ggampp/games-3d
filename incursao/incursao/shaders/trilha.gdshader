shader_type spatial;
#include "res://shaders/ambiente.gdshaderinc"
// Trilha de veículo no mato (scripts/road.gd): barro nos sulcos, folhiço onde a roda não passa, marcas
// velhas de pneu e poças nos buracos. COLOR: R chão pelado, G altura da água, B fundo do buraco.
// UV: metros para o lado do meio e metros ao longo.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D folhico : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D folhico_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D lama : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lama_n : filter_linear_mipmap, repeat_enable;
uniform vec3 tom = vec3(1.0);
uniform vec3 barro = vec3(1.0);
uniform vec3 agua = vec3(0.085, 0.060, 0.036); // poça barrenta
uniform float wet = 1.0;
const int MEXIDAS = 24;
uniform vec4 ondas[MEXIDAS]; // onde uma roda ou bota mexeu na poça: x, z, há quantos segundos, força (Terrain.stir)
uniform int quantas = 0;
varying vec3 wpos;
uniform sampler2D espelho : filter_linear, repeat_disable; // a mata vista de cabeça para baixo (scripts/espelho.gd)
uniform mat4 espelho_de; // da posição no mundo para a foto do espelho
uniform float espelho_nivel = 0.0;
uniform float reflete = 0.0;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 at = wpos.xz;
	float n1 = texture(noise_tex, at * 0.035).r;
	float n2 = texture(noise_tex, at * 0.21 + 0.3).r;
	float n0 = texture(noise_tex, at.yx * 0.0047 + 0.17).r;
	vec2 ua = at * 0.36;
	vec2 uc = mat2(vec2(0.94, -0.34), vec2(0.34, 0.94)) * at * 0.31;
	vec3 na = texture(folhico_n, ua).rgb;
	vec3 nc = texture(lama_n, uc).rgb;
	vec3 soil = texture(folhico, ua).rgb * 0.80;
	vec3 dirt = texture(lama, uc).rgb;
	dirt = mix(dirt, vec3(dot(dirt, vec3(0.3, 0.6, 0.1))), 0.30) * barro;
	float mud = smoothstep(0.34, 0.60, COLOR.r * 0.80 + 0.10 + (n2 - 0.5) * 0.55 + (nc.b - na.b) * 0.40);
	// marcas velhas de pneu no fundo do sulco, comidas pela chuva
	float sulco = 1.0 - smoothstep(0.10, 0.24, abs(abs(UV.x) - 0.63));
	float gomo = fract(UV.y * 5.5 + abs(abs(UV.x) - 0.63) * 5.0);
	float garra = smoothstep(0.12, 0.28, gomo) * smoothstep(0.72, 0.55, gomo) * sulco * smoothstep(0.42, 0.62, n2 * 0.6 + n1 * 0.4) * (1.0 - COLOR.b);
	float deep = (COLOR.g - 0.5) * 0.5 + (0.45 - nc.b) * 0.05; // metros de água, com a beira recortada pelos torrões
	vec2 mexe = vec2(0.0); // inclinação das ondas
	float alta = 0.0; // altura delas, para a crista pegar luz
	float turva = 0.0; // barro levantado do fundo
	if (quantas > 0 && deep > -0.10) {
		float abre = 0.0;
		for (int i = 0; i < quantas; i++) {
			vec2 d = wpos.xz - ondas[i].xy;
			float r = length(d);
			if (r > 2.4) { continue; }
			float idade = ondas[i].z;
			float forca = ondas[i].w;
			float frente = 0.12 + idade * 0.85; // a crista anda a menos de um metro por segundo
			float crista = r - frente;
			float vive = exp(-abs(crista) * 3.6) * forca * exp(-idade * 1.05) * smoothstep(0.02, 0.10, r);
			mexe += d / max(r, 0.02) * sin(crista * 23.0) * vive;
			alta += cos(crista * 23.0) * vive;
			abre += forca * exp(-idade * 3.0) * (smoothstep(0.36, 0.08, r) - 0.45 * smoothstep(0.62, 0.42, r) * smoothstep(0.30, 0.42, r));
			turva += forca * exp(-idade * 0.55) * smoothstep(1.1, 0.15, r);
		}
		deep -= 0.085 * clamp(abre, -0.6, 1.3); // a roda abre a água e a empurra para as beiras; depois ela volta
		turva = min(turva, 1.0);
	}
	float puddle = smoothstep(-0.002, 0.016, deep);
	float damp = max(smoothstep(-0.13, 0.0, deep), max(COLOR.b * 0.55, sulco * 0.35) * min(1.0, 0.35 + 0.5 * wet));
	vec3 bump = mix(na, nc, mud);
	vec3 c = mix(soil, dirt, mud) * (0.72 + 0.55 * n1) * (0.84 + 0.32 * n0) * tom;
	c *= (0.55 + 0.6 * bump.b) * (1.0 - 0.34 * garra * mud);
#ifdef CHUVA
	damp = max(damp, 0.45 + 0.35 * n2);
#endif
	c = mix(c, c * 0.46, damp);
	c = mata_neve(c, 1.0 - 0.75 * mud, n2 * 0.6 + bump.b * 0.5);
	vec3 poca = agua * barro * (0.55 + 0.6 * exp(-max(deep, 0.0) * 14.0));
	poca = mix(poca, vec3(0.155, 0.103, 0.060) * barro, turva * 0.75);
	poca *= clamp(1.0 + 0.60 * alta, 0.55, 1.9);
	ALBEDO = mix(c, poca, puddle * 0.90);
	ROUGHNESS = mix(mix(0.94, 0.46, damp), 0.06 + 0.16 * turva, puddle);
	SPECULAR = mix(mix(0.25, 0.5, damp), 0.8, puddle);
	vec2 tilt = (bump.rg * 2.0 - 1.0) * (1.0 - puddle);
#ifdef CHUVA
	if (puddle > 0.1) { tilt += mata_pingos(wpos.xz, TIME) * 0.22 * puddle * smoothstep(24.0, 7.0, distance(CAMERA_POSITION_WORLD, wpos)); }
#endif
	tilt += clamp(mexe, vec2(-1.0), vec2(1.0)) * 0.62 * puddle;
	tilt += (vec2(texture(noise_tex, at * 0.9 + TIME * 0.035).r, texture(noise_tex, at.yx * 0.9 - TIME * 0.028).r) - 0.5) * 0.055 * puddle; // a brisa
	vec3 up = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, puddle)); // a água é plana, mesmo no fundo do buraco
	NORMAL = normalize(up + (VIEW_MATRIX * vec4(tilt.x, 0.0, tilt.y, 0.0)).xyz * 1.1);
	if (reflete > 0.0 && puddle > 0.02) {
		// a foto pode ser do quadro anterior: o lugar nela sai da posição na água, e não da tela
		vec4 q = espelho_de * vec4(wpos.x, espelho_nivel, wpos.z, 1.0);
		vec2 uv = q.xy / max(q.w, 0.01) * 0.5 + 0.5;
		uv.y = 1.0 - uv.y;
		uv += tilt * vec2(0.09, 0.14);
		vec2 fora = max(-uv, uv - 1.0);
		float raspa = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		float quanto = puddle * reflete * (0.30 + 0.62 * raspa * raspa) * (1.0 - 0.7 * turva) * smoothstep(0.08, 0.0, max(fora.x, fora.y));
		ALBEDO *= 1.0 - quanto;
		SPECULAR *= 1.0 - 0.6 * quanto;
		EMISSION = texture(espelho, clamp(uv, 0.003, 0.997)).rgb * quanto;
	}
	FOG = mata_nevoa(wpos - CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD);
}
