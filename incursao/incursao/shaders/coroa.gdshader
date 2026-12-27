shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
// Coroa de gotas de um pingo no chão: abre e some. De pé, virada para a câmera.
uniform vec3 cor = vec3(0.6);
varying float idade;

void vertex() {
	idade = INSTANCE_CUSTOM.y;
	vec3 root = MODEL_MATRIX[3].xyz;
	vec2 to = normalize(CAMERA_POSITION_WORLD.xz - root.xz + vec2(0.0001));
	float s = MODEL_MATRIX[0].x;
	vec3 w = root + vec3(to.y, 0.0, -to.x) * VERTEX.x * s * (0.5 + idade) + vec3(0.0, VERTEX.y * s, 0.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float arco = idade * 0.9 * (1.0 - p.x * p.x * 0.7) * (1.35 - idade); // altura das gotas
	float gota = 1.0 - smoothstep(0.05, 0.16, abs(p.y - arco));
	gota *= 0.45 + 0.55 * step(0.0, sin(p.x * 17.0));
	ALBEDO = cor;
	ALPHA = gota * (1.0 - abs(p.x)) * (1.0 - idade) * 0.55;
}
