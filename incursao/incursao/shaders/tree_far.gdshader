shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled, ambient_light_disabled, shadows_disabled;
#include "res://shaders/ambiente.gdshaderinc"
// Árvore de longe: uma imagem que gira para a câmera e escolhe, entre 8 fotos em volta do tronco,
// a do lado de onde se olha. Perto da câmera o cartão some e quem aparece é o modelo (forest.gd).
uniform sampler2D cor : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D lado : filter_linear_mipmap, repeat_disable; // para onde aponta cada folha
uniform float near = 46.0;
uniform float tall = 1.0;
varying vec2 yaw_cs;
varying vec3 shade;
varying flat vec2 cell;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float wide = length(MODEL_MATRIX[0].xyz);
	float high = length(MODEL_MATRIX[1].xyz);
	vec3 eye = CAMERA_POSITION_WORLD;
	vec2 to = normalize(eye.xz - root.xz + vec2(0.0001));
	float yaw = atan(MODEL_MATRIX[2].x, MODEL_MATRIX[2].z);
	float side = floor(fract((atan(to.x, to.y) - yaw) / TAU + 1.0) * 8.0 + 0.5);
	side = mod(side, 8.0);
	cell = vec2(mod(side, 4.0), floor(side / 4.0));
	vec3 right = vec3(to.y, 0.0, -to.x);
	vec3 w = root + right * VERTEX.x * wide + vec3(0.0, VERTEX.y * high, 0.0);
	if (distance(eye, root + vec3(0.0, tall * high * 0.5, 0.0)) < near) { w = root; }
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	yaw_cs = vec2(cos(yaw), sin(yaw));
	float dice = fract(sin(dot(root.xz, vec2(12.9, 78.2))) * 43758.5); // o mesmo tom de foliage.gdshader
	shade = (0.75 + 0.5 * dice) * mix(vec3(1.10, 1.0, 0.80), vec3(0.90, 1.0, 1.05), fract(dice * 7.0));
}

void fragment() {
	vec2 uv = (cell + clamp(UV, 0.004, 0.996)) * vec2(0.25, 0.5);
	vec4 t = texture(cor, uv);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec2 passo = fwidth(uv) * vec2(textureSize(cor, 0)); // o OpenGL dos celulares não diz o nível: a conta é esta
	float far = max(0.0, log2(max(max(passo.x, passo.y), 1.0)));
#else
	float far = max(0.0, textureQueryLod(cor, uv).x);
#endif
	if (t.a * (1.0 + far * 0.30) < 0.45) { discard; }
	vec3 n = texture(lado, uv).rgb * 2.0 - 1.0;
	n = normalize(vec3(n.x * yaw_cs.x + n.z * yaw_cs.y, n.y, -n.x * yaw_cs.y + n.z * yaw_cs.x));
	vec3 c = mata_neve_folha(t.rgb * shade, abs(n.y), 0.55);
	c *= MOLHA;
	ALBEDO = c;
	BACKLIGHT = c * vec3(0.40, 0.46, 0.20);
	ROUGHNESS = 0.8;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	EMISSION = mata_ambiente(c, n.y) + mata_brilho(abs(n.y), 0.6, min(0.7, c.g * 5.0));
	FOG = mata_nevoa(mat3(INV_VIEW_MATRIX) * VERTEX, CAMERA_POSITION_WORLD);
}
