shader_type spatial;
render_mode ambient_light_disabled, cull_disabled, depth_draw_never, skip_vertex_transform, shadows_disabled;
#include "res://shaders/ambiente.gdshaderinc"
// A água que sobe dos lados do casco em velocidade (scripts/wake.gd). Cada coluna é o instante em que ela saiu, cada
// linha, gotas lançadas mais ou menos alto; cada ponto segue a sua parábola desde onde o barco estava.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 lugar[24]; // x, z e o rumo da proa
uniform vec4 forca[24]; // a bombordo, a boreste, velocidade, idade
uniform vec2 corrido[24];
uniform vec4 medida; // sobe e abre (m/s), meia boca, quanto atrás do meio sai
uniform float agua;
varying vec4 dado; // ao longo da saída, linha, idade de 0 a 1, força
varying vec3 wpos;

void vertex() {
	int i = int(VERTEX.x + 0.5);
	int f = int(VERTEX.z + 0.5);
	float w = VERTEX.y;
	float lado = f % 2 == 0 ? -1.0 : 1.0; // -1 bombordo
	float dentro = f > 1 ? 1.0 : 0.0; // folha de dentro, mais em pé, que dá corpo
	vec2 proa = normalize(lugar[i].zw + vec2(1e-5, 0.0));
	vec2 dir = vec2(-proa.y, proa.x);
	float k = lado < 0.0 ? forca[i].x : forca[i].y;
	float idade = forca[i].w;
	float freia = (1.0 - exp(-1.5 * idade)) / 1.5;
	float ondula = 1.0 + 0.16 * sin(corrido[i].x * 1.9 + float(f) * 2.0) + 0.10 * sin(corrido[i].x * 4.7 + float(f));
	float alto = medida.x * sqrt(k) * ondula * mix(1.0, 0.82, dentro);
	float abre = medida.y * (0.55 + 0.45 * k) * mix(1.0, 0.52, dentro);
	float fora = medida.z + abre * (0.38 + 0.62 * w) * freia;
	float frente = -medida.w * mix(1.0, 3.0, dentro) + forca[i].z * (0.30 + 0.12 * w) * freia;
	float y = 0.02 + alto * pow(w, 0.8) * idade - 4.9 * idade * idade;
	vec2 p = lugar[i].xy + proa * frente + dir * lado * fora;
	wpos = vec3(p.x, agua + max(y, -0.10), p.y);
	dado = vec4(corrido[i].x + float(f) * 7.3, w, idade / 0.95, k);
	VERTEX = (VIEW_MATRIX * vec4(wpos, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(dir.x * lado * 0.5, 1.0, dir.y * lado * 0.5, 0.0)).xyz);
}

void fragment() {
	if (dado.w < 0.01 || wpos.y < agua - 0.08) discard;
	float s = dado.x;
	float w = dado.y;
	float a = dado.z;
	float massa = texture(noise_tex, vec2(s * 0.13 + w * 0.22, w * 0.42 - a * 0.20)).r;
	float risco = texture(noise_tex, vec2(s * 0.62 + w * 0.5, w * 1.5 - a * 0.55)).r;
	float fino = texture(noise_tex, vec2(s * 1.6 - w * 1.1, w * 4.2 - a * 1.9 + 0.37)).r;
	float n = massa * 0.44 + risco * 0.26 + fino * 0.30;
	float crista = 0.98 + 1.1 * (massa - 0.5) + 0.7 * (risco - 0.5) - 0.16 * a; // uns jatos sobem mais que os outros
	float cheio = 1.0 - smoothstep(crista - 0.34, crista, w);
	float falta = 0.27 + 0.20 * a + 0.13 * w - 0.12 * dado.w;
	float corpo = smoothstep(falta - 0.03, falta + 0.22, n) * cheio;
	float nuvem = (1.0 - smoothstep(crista - 0.55, crista + 0.02, w)) * (0.34 + 0.55 * massa) * (1.0 - 0.55 * a);
	float gota = smoothstep(0.58, 0.70, fino * 0.7 + risco * 0.42) * smoothstep(1.0, 0.75, w) * (0.35 + 0.5 * a);
	float al = max(1.0 - (1.0 - corpo * mix(0.80, 0.42, a)) * (1.0 - nuvem), gota * 0.7) * min(1.0, dado.w * 1.6) * smoothstep(1.0, 0.70, a) * smoothstep(0.0, 0.05, a);
	al *= smoothstep(0.5, 2.4, distance(CAMERA_POSITION_WORLD, wpos));
	vec3 c = vec3(0.80, 0.79, 0.74) * (0.72 + 0.4 * n);
	ALBEDO = c * 0.42;
	EMISSION = mata_ambiente(c, 0.9) * 0.60;
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
	ALPHA = clamp(al, 0.0, 1.0);
	FOG = mata_nevoa(wpos - CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD);
}
