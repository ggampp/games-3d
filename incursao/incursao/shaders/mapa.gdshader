shader_type canvas_item;
// Carta topográfica do lugar da missão, desenhada uma vez a partir da grade de alturas (Relief).

uniform sampler2D altura : filter_linear, repeat_disable;
uniform vec2 grade; // quantos pontos a grade tem
uniform float nivel; // da água
uniform vec3 mata : source_color;
uniform vec3 clara : source_color;
uniform vec3 agua : source_color;
uniform vec3 margem : source_color;
uniform float neve = 0.0;

float h(vec2 m) { // média de quatro pontos, para as curvas não mostrarem a grade
	vec2 p = (m + 0.5) / grade;
	vec2 e = 0.75 / grade;
	return (texture(altura, p + vec2(e.x, e.y)).r + texture(altura, p + vec2(-e.x, e.y)).r + texture(altura, p + vec2(e.x, -e.y)).r + texture(altura, p + vec2(-e.x, -e.y)).r) * 0.25;
}

void fragment() {
	vec2 m = UV * (grade - 1.0); // metros a partir do canto noroeste
	float y = h(m);
	vec2 lado = vec2(h(m + vec2(1.2, 0.0)) - h(m - vec2(1.2, 0.0)), h(m + vec2(0.0, 1.2)) - h(m - vec2(0.0, 1.2))) / 2.4;
	float luz = dot(normalize(vec3(-lado.x * 2.2, 1.0, -lado.y * 2.2)), normalize(vec3(-0.6, 0.9, -0.6)));
	vec3 cor = mix(mata, clara, clamp(0.10 + y * 0.10, 0.0, 0.55));
	cor = mix(cor, vec3(0.40, 0.44, 0.46), neve * 0.55);
	cor *= 0.58 + 0.95 * luz;
	float curva = y - 0.5; // uma linha por metro, sem riscar o que é plano
	float risco = abs(fract(curva - 0.5) - 0.5) / max(fwidth(curva), 0.0001);
	cor = mix(cor, cor * 1.55 + 0.03, (1.0 - smoothstep(0.5, 1.6, risco)) * step(0.2, y) * 0.65);
	float fundo = nivel - y;
	cor = mix(cor, margem, smoothstep(-0.45, 0.0, fundo));
	cor = mix(cor, mix(agua * 0.95, agua * 0.62, smoothstep(0.0, 0.9, fundo)), smoothstep(0.0, 0.10, fundo));
	COLOR = vec4(cor, 1.0);
}
