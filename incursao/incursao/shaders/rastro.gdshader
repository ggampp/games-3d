shader_type spatial;
render_mode ambient_light_disabled, cull_disabled, depth_draw_never, skip_vertex_transform, shadows_disabled;
#include "res://shaders/ambiente.gdshaderinc"
// Esteira do barco: fita de espuma deitada na água, atrás da popa (scripts/wake.gd).
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 lugar[40]; // x, z e o rumo da proa
uniform vec4 dado[40]; // idade de 0 a 1, força, percorrido
uniform float largura = 2.4;
uniform float agua;
varying vec4 d; // ao longo, de lado (-1 a 1), idade, força
varying vec3 wpos;

void vertex() {
	int i = int(VERTEX.x + 0.5);
	float u = VERTEX.y * 2.0 - 1.0;
	vec2 proa = normalize(lugar[i].zw + vec2(1e-5, 0.0));
	vec2 dir = vec2(-proa.y, proa.x);
	float idade = dado[i].x;
	float larg = largura * (0.42 + 0.58 * sqrt(min(1.0, idade * 3.0))) * (1.0 + 0.6 * idade);
	vec2 p = lugar[i].xy + dir * u * larg;
	wpos = vec3(p.x, agua, p.y);
	d = vec4(dado[i].z, u, idade, dado[i].y);
	VERTEX = (VIEW_MATRIX * vec4(wpos, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}

void fragment() {
	if (d.w < 0.01) discard;
	float x = abs(d.y);
	float a = d.z;
	float e = texture(noise_tex, vec2(d.x * 0.11, d.y * 0.55 + 0.5)).r;
	float m = texture(noise_tex, vec2(d.x * 0.31 + 0.4, d.y * 1.3)).r;
	float f = texture(noise_tex, vec2(d.x * 0.93, d.y * 2.7 + 0.2)).r;
	float n = e * 0.45 + m * 0.30 + f * 0.25;
	float miolo = smoothstep(0.66, 0.10, x + 0.7 * (e - 0.5)) * (1.0 - a) * (1.0 - 0.5 * a); // faixa branca no meio
	float renda = smoothstep(0.50, 0.66, m * 0.55 + f * 0.45 - 0.14 * a) * smoothstep(1.0, 0.72, x) * (1.0 - a); // renda de espuma em volta
	float leite = smoothstep(1.0, 0.25, x) * (1.0 - a) * 0.26; // água clareada pelas bolhas
	float al = clamp(max(miolo * smoothstep(0.40, 0.62, n + 0.12 * (1.0 - a)), max(renda * 0.7, leite)) * d.w, 0.0, 0.92);
	vec3 c = mix(vec3(0.34, 0.27, 0.17), vec3(0.80, 0.78, 0.70), clamp(max(miolo * n * 1.7, renda), 0.0, 1.0));
	ALBEDO = c * mix(0.22, 0.34, n);
	EMISSION = mata_ambiente(c, 0.9) * 0.52;
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
	ALPHA = al;
	FOG = mata_nevoa(wpos - CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD);
}
