shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "res://shaders/ambiente.gdshaderinc"
// Bandeira do Brasil ao vento: losango, círculo, faixa e um punhado de estrelas.
void vertex() {
	float k = UV.x;
	VERTEX.z += k * (0.16 * sin(TIME * 3.4 - k * 6.5) + 0.05 * sin(TIME * 7.1 - k * 13.0 + UV.y * 3.0));
	VERTEX.y -= k * k * 0.12;
}
float estrela(vec2 p, vec2 c) { return 1.0 - smoothstep(0.010, 0.017, length(p - c)); }
void fragment() {
	vec2 p = (UV - 0.5) * vec2(20.0, 14.0); // em módulos
	vec3 c = vec3(0.0, 0.33, 0.10);
	float los = abs(p.x) / 8.3 + abs(p.y) / 5.3;
	c = mix(c, vec3(0.93, 0.62, 0.0), 1.0 - smoothstep(0.985, 1.01, los));
	float r = length(p);
	if (r < 3.55) {
		vec3 azul = vec3(0.0, 0.03, 0.22);
		float arco = length(p - vec2(-2.0, 7.0)); // a faixa é um arco com centro abaixo, à esquerda
		vec2 q = p / 3.5;
		float s = 0.0;
		s += estrela(q, vec2(0.12, 0.42)) + estrela(q, vec2(0.02, 0.66)) + estrela(q, vec2(0.22, 0.60)) + estrela(q, vec2(-0.10, 0.52));
		s += estrela(q, vec2(-0.52, 0.30)) + estrela(q, vec2(-0.66, 0.12)) + estrela(q, vec2(-0.40, 0.55)) + estrela(q, vec2(0.52, 0.48));
		s += estrela(q, vec2(0.64, 0.30)) + estrela(q, vec2(0.46, 0.70)) + estrela(q, vec2(0.70, 0.52)) + estrela(q, vec2(0.18, -0.52));
		azul = mix(azul, vec3(0.9), clamp(s, 0.0, 1.0));
		azul = mix(azul, vec3(0.9), smoothstep(7.95, 8.02, arco) * (1.0 - smoothstep(8.46, 8.53, arco)));
		c = mix(azul, c, smoothstep(3.46, 3.54, r));
	}
	ALBEDO = c * 0.8;
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
	BACKLIGHT = c * 0.25;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	EMISSION = mata_ambiente(ALBEDO, 0.4);
}
