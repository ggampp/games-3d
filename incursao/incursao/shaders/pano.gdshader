shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, diffuse_lambert_wrap, specular_disabled; // com brilho, a dobra estoura em preto
#include "res://shaders/ambiente.gdshaderinc"
// Pano calculado em shaders/pano_molas.glsl: aqui só se lê onde está cada ponto e se alisa entre eles.
uniform sampler2D folha : filter_nearest, repeat_disable; // o lugar de cada ponto, no mundo
uniform ivec2 quadro; // canto deste pano na folha
uniform ivec2 pontos; // colunas e linhas
uniform sampler2D foto : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 repete = vec2(1.0); // quantas vezes a foto cabe no pano
uniform float corta = 0.0; // 1: o fundo da foto é transparente (roupa, rede, bandeira)
uniform vec3 tom : source_color = vec3(1.0);
uniform float passa = 0.35; // luz que atravessa
uniform float aspero = 0.8;
uniform vec2 trama = vec2(600.0); // fios por lado, para ver de perto
varying vec4 nevoa_aqui;

vec3 le(ivec2 k) {
	ivec2 c = clamp(k, ivec2(0), pontos - 1);
	vec3 p = texelFetch(folha, quadro + c, 0).xyz;
	if (c == k) { return p; }
	ivec2 d = clamp(2 * c - k, ivec2(0), pontos - 1); // passou da beira: espelha, para a borda não encolher
	return 2.0 * p - texelFetch(folha, quadro + d, 0).xyz;
}
vec4 peso(float t) { return 0.5 * vec4(((2.0 - t) * t - 1.0) * t, (3.0 * t - 5.0) * t * t + 2.0, ((4.0 - 3.0 * t) * t + 1.0) * t, (t - 1.0) * t * t); }
vec4 rumo(float t) { return 0.5 * vec4((4.0 - 3.0 * t) * t - 1.0, (9.0 * t - 10.0) * t, (8.0 - 9.0 * t) * t + 1.0, (3.0 * t - 2.0) * t); }

void vertex() {
	vec2 g = UV * vec2(pontos - 1);
	ivec2 b = min(ivec2(g), pontos - 2);
	vec2 t = g - vec2(b);
	vec4 wx = peso(t.x), dx = rumo(t.x), wy = peso(t.y), dy = rumo(t.y);
	vec3 p = vec3(0.0), u = vec3(0.0), v = vec3(0.0);
	for (int j = 0; j < 4; j++) {
		vec3 l = vec3(0.0), m = vec3(0.0);
		for (int i = 0; i < 4; i++) {
			vec3 q = le(b + ivec2(i - 1, j - 1));
			l += q * wx[i];
			m += q * dx[i];
		}
		p += l * wy[j];
		u += m * wy[j];
		v += l * dy[j];
	}
	VERTEX = p; // o nó fica na origem do mundo
	vec3 n = cross(v, u);
	NORMAL = length(n) > 1e-9 ? normalize(n) : vec3(0.0, 1.0, 0.0);
	nevoa_aqui = mata_nevoa(p - CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD);
}

void fragment() {
	vec4 f = texture(foto, mix(vec2(0.003), vec2(0.997), UV) * repete);
	if (corta > 0.5 && f.a < 0.5) { discard; }
	vec3 c = f.rgb * tom;
	vec2 fio = UV * trama;
	float perto = 1.0 - smoothstep(0.25, 0.9, length(fwidth(fio)));
	c *= 1.0 - 0.10 * perto * (sin(fio.x * 6.283) * sin(fio.y * 6.283));
	if (!(dot(NORMAL, NORMAL) > 0.2)) { NORMAL = normalize(cross(dFdx(VERTEX), dFdy(VERTEX))); } // dobra fechada: a normal se anula
	if (!FRONT_FACING) { NORMAL = -NORMAL; c *= 0.86; }
	c *= MOLHA;
	ALBEDO = c;
	ROUGHNESS = aspero;
	SPECULAR = 0.25;
	BACKLIGHT = c * passa;
	vec3 cima = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	EMISSION = mata_ambiente(ALBEDO, cima.y);
	FOG = nevoa_aqui;
}
