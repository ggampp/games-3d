shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "res://shaders/ambiente.gdshaderinc"
// Bandeira de cetim ao vento. O desenho vem de art/texturas/bandeira.webp; aqui ficam as ondas,
// as dobras que saem do canto preso, a tarja branca com ilhoses e o brilho do tecido.
uniform sampler2D pano : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 tamanho = vec2(4.5, 3.15);
uniform float atraso = 0.0; // segundos: duas bandeiras no mesmo mastro não batem juntas
const float TARJA = 0.034; // parte do comprimento que é a tarja do mastro
varying float dobra;

// Quanto cada ponto sai do plano, com `k` 0 no mastro e 1 na ponta, `v` 0 em cima e 1 embaixo.
float onda(float k, float v) {
	float t = TIME + atraso;
	float rajada = 0.80 + 0.20 * sin(t * 0.43) + 0.12 * sin(t * 0.97 + 1.0);
	float solto = smoothstep(0.0, 0.55, k) * (0.55 + 0.45 * k);
	float z = 0.30 * sin(k * 7.2 - t * 3.1 + v * 1.1);
	z += 0.15 * sin(k * 12.5 - t * 4.7 - v * 3.4 + 0.8);
	z += 0.055 * sin(k * 23.0 - t * 7.3 + v * 7.0);
	// dobras em leque, a partir do canto de cima do mastro
	float leque = atan(v + 0.04, k + 0.05);
	z += 0.085 * sin(leque * 17.0 - t * 0.7) * smoothstep(0.02, 0.25, k) * (1.0 - 0.5 * k);
	return z * solto * rajada;
}
vec3 ponto(vec2 uv) {
	float k = uv.x;
	float cai = k * k * (0.34 + 0.05 * sin((TIME + atraso) * 1.3)); // a ponta pesa
	return vec3(uv.x * tamanho.x * (1.0 - 0.055 * k), -uv.y * tamanho.y - cai - 0.10 * k * sin(k * 5.0 - (TIME + atraso) * 2.2), onda(uv.x, uv.y));
}
void vertex() {
	vec3 p = ponto(UV);
	vec3 a = ponto(UV + vec2(0.012, 0.0)) - p;
	vec3 b = ponto(UV + vec2(0.0, 0.016)) - p;
	VERTEX = p;
	NORMAL = normalize(cross(b, a));
	TANGENT = normalize(a);
	BINORMAL = normalize(b);
	dobra = onda(UV.x + 0.03, UV.y) + onda(UV.x - 0.03, UV.y) - 2.0 * p.z; // fundo ou crista
}
void fragment() {
	// a lei manda as duas faces serem iguais: atrás, o desenho não aparece espelhado
	vec2 uv = vec2((UV.x - TARJA) / (1.0 - TARJA), UV.y);
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	float lado = FRONT_FACING ? 1.0 : -1.0;
	uv.x = 0.5 + (uv.x - 0.5) * lado;
	vec3 c = textureGrad(pano, uv, dx, dy).rgb;
	float brilho = 0.36;
	if (UV.x < TARJA) {
		c = vec3(0.80, 0.80, 0.76);
		brilho = 0.85;
		vec2 m = vec2((UV.x - TARJA * 0.5) * tamanho.x, (0.5 - abs(UV.y - 0.5)) * tamanho.y - 0.085);
		float r = length(m);
		c = mix(c, vec3(0.42, 0.40, 0.34), smoothstep(0.044, 0.040, r));
		c = mix(c, vec3(0.03), smoothstep(0.022, 0.018, r));
		c *= 1.0 - 0.25 * smoothstep(0.0022, 0.0012, abs(UV.x - TARJA + 0.003));
	}
	// trama: some de longe
	vec2 fio = UV * tamanho * 420.0;
	float perto = 1.0 - smoothstep(0.25, 0.9, length(fwidth(fio)));
	c *= 1.0 - 0.10 * perto * (sin(fio.x * 6.283) * sin(fio.y * 6.283));
	c *= 1.0 + clamp(-dobra * 11.0 * lado, -0.42, 0.22);
	ALBEDO = c * 0.86;
	ROUGHNESS = brilho;
	SPECULAR = 0.45;
	BACKLIGHT = c * 0.42; // contra o sol, o pano acende
	vec3 cima = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	EMISSION = mata_ambiente(ALBEDO, cima.y * 0.8 + 0.35);
}
