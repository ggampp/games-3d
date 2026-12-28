shader_type spatial;
render_mode ambient_light_disabled;
#include "res://shaders/ambiente.gdshaderinc"
// Lataria, bancos e pneus dos veículos: relevo tirado da própria pintura, tinta gasta nas quinas, poeira em
// cima e barro que sobe das rodas conforme o carro anda (`sujo`, por Vehicle._grime).
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 terra = vec3(1.0); // tom da terra desta mata
uniform float eixo = 1.09; // metros do meio até cada eixo
global uniform float molhado;
instance uniform float sujo = 0.25; // 0 lavado, 1 coberto de barro
instance uniform float roda = 0.0; // 1 nas rodas: suja por igual, e a borracha não descasca
instance uniform float fresco = 0.0; // barro ainda molhado, que brilha
varying vec3 onde; // no espaço do modelo, em metros: o barro não escorrega pela lataria
varying vec3 rumo;
varying vec4 nevoa_aqui;

void vertex() {
	onde = VERTEX;
	rumo = NORMAL;
	nevoa_aqui = mata_nevoa((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD);
}

void fragment() {
	vec3 c = texture(skin, UV).rgb;
	vec3 n = normalize(NORMAL);
	float perto = 1.0 - smoothstep(9.0, 22.0, length(VERTEX));
	// o desenho da pintura vira relevo: frestas, rebites e a trama do banco
	float claro = dot(c, vec3(0.35, 0.55, 0.10));
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 rx = cross(dy, n);
	vec3 ry = cross(n, dx);
	float det = dot(dx, rx);
	vec3 sobe = sign(det) * (dFdx(claro) * rx + dFdy(claro) * ry);
	vec3 liso = n;
	sobe *= 0.045 * perto / max(abs(det), 1e-9);
	n = normalize(n - sobe * min(1.0, 0.55 / max(length(sobe), 1e-4))); // no triângulo visto de raspão a conta estoura
	// ruído preso ao carro, pelo lado que cada face olha
	vec3 lado = abs(normalize(rumo));
	vec2 chapa = lado.x > lado.y && lado.x > lado.z ? onde.zy : (lado.y > lado.z ? onde.xz : onde.xy);
	float g1 = texture(noise_tex, chapa * 0.33).r;
	float g2 = texture(noise_tex, chapa * 1.7 + 0.31).r;
	float g3 = texture(noise_tex, chapa * 6.3 + 0.7).r;
	// quina: onde a normal vira depressa, a tinta foi embora
	float quina = length(fwidth(liso)) / max(length(fwidth(VERTEX)), 0.0005);
	float gasto = smoothstep(24.0, 70.0, quina) * smoothstep(0.50, 0.66, g2 * 0.55 + g3 * 0.30 + g1 * 0.25) * (1.0 - roda) * perto;
	c = mix(c, vec3(0.30, 0.27, 0.23), gasto * 0.38);
	float cima = (INV_VIEW_MATRIX * vec4(n, 0.0)).y;
	// poeira fina no que olha para cima, e barro que sobe das caixas de roda
	float po = (0.10 + 0.40 * sujo) * smoothstep(0.35, 0.95, cima) * (0.45 + 0.9 * g1) * (1.0 - molhado) * (1.0 - roda);
	float alto = mix(onde.y / 0.95, 0.12, roda);
	float arco = (1.0 - roda) * 0.42 * exp(-4.0 * pow(abs(onde.z) - eixo, 2.0)) * smoothstep(1.25, 0.55, onde.y);
	float lama = sujo * 1.35 + arco * sujo - alto * 0.80 + (g1 - 0.5) * 0.70 + (g2 - 0.5) * 0.55 + (g3 - 0.5) * 0.45 - 0.16;
	lama = mix(smoothstep(0.0, 0.34, lama), smoothstep(-0.55, 0.75, lama) * 0.92, roda);
	lama *= 1.0 - 0.45 * roda * smoothstep(0.06, 0.02, claro) * (1.0 - sujo); // o fundo dos gomos segura menos
	float respingo = smoothstep(0.66, 0.74, g3 * 0.8 + 0.22 * g2) * smoothstep(0.10, 0.7, sujo) * smoothstep(1.7, 0.6, onde.y);
	lama = max(lama, respingo * 0.85);
	vec3 barro = mix(vec3(0.128, 0.086, 0.057), vec3(0.056, 0.036, 0.023), max(fresco, molhado)) * mix(vec3(1.0), terra, 0.5) * (0.55 + 0.55 * g2 + 0.45 * g3);
	barro *= mix(1.0, 0.55 + 7.0 * min(claro, 0.10), roda); // o desenho do pneu continua por baixo
	c = mix(c, vec3(0.215, 0.165, 0.115) * mix(vec3(1.0), terra, 0.5), clamp(po, 0.0, 0.6));
	c = mix(c, barro, lama * 0.90);
	float agua = max(molhado, 0.0) * (1.0 - 0.5 * lama);
	ALBEDO = c * (1.0 - 0.22 * agua);
	NORMAL = n;
	float tinta = mix(0.46, 0.86, roda) + 0.22 * po;
	ROUGHNESS = mix(mix(mix(tinta, 0.35, gasto), 0.18, agua * 0.8), mix(0.95, 0.42, max(fresco, molhado)), lama);
	SPECULAR = mix(mix(0.5, 0.2, roda), 0.25, lama);
	METALLIC = gasto * 0.4;
	// o céu escorre na chapa de raspão: o lugar de um reflexo de verdade, que não cabe no quadro
	float raspa = 1.0 - clamp(dot(n, VIEW), 0.0, 1.0);
	vec3 brilho = nevoa_cor * (0.035 + 0.55 * raspa * raspa * raspa * raspa) * smoothstep(-0.1, 0.9, cima) * (1.0 - lama) * (1.0 - 0.8 * roda) * (1.0 - po) * (1.0 + 1.2 * agua);
	float baixo = mix(0.55, 1.0, smoothstep(0.1, 0.8, onde.y + roda));
	EMISSION = mata_ambiente(ALBEDO, cima) * baixo + brilho;
	FOG = nevoa_aqui;
}
