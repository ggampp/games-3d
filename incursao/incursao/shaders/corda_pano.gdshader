shader_type spatial;
render_mode ambient_light_disabled;
#include "res://shaders/ambiente.gdshaderinc"
// Corda entre um lugar fixo e um ponto do pano. A malha é um cilindro de altura 1 e raio 1.
uniform sampler2D folha : filter_nearest, repeat_disable;
uniform ivec2 ponto;
uniform vec3 fixo;
uniform float grossura = 0.007;
uniform float folga = 0.0; // comprimento da corda: o que sobra faz barriga
uniform sampler2D foto : source_color, filter_linear_mipmap, repeat_enable;
void vertex() {
	vec3 a = fixo;
	vec3 b = texelFetch(folha, ponto, 0).xyz;
	vec3 d = b - a;
	float l = max(length(d), 0.001);
	vec3 y = d / l;
	vec3 x = normalize(cross(y, abs(y.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
	vec3 z = cross(x, y);
	float t = VERTEX.y + 0.5;
	vec3 lado = x * VERTEX.x + z * VERTEX.z;
	VERTEX = a + d * t + lado * grossura;
	VERTEX.y -= sqrt(max(0.0, folga * folga - l * l)) * 0.6 * 4.0 * t * (1.0 - t) * 0.5;
	NORMAL = normalize(lado + vec3(1e-5));
	UV = vec2(UV.x, t * l * 14.0);
}
void fragment() {
	ALBEDO = texture(foto, UV).rgb;
	ROUGHNESS = 1.0;
	EMISSION = mata_ambiente(ALBEDO, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
}
