shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
// Lona que desaba: `fall` vai de 0 (em pé) a 1 (amontoada no chão).
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float fall = 0.0;
uniform vec2 lean = vec2(0.0);
uniform float half_size = 3.0;

void vertex() {
	vec2 p = VERTEX.xz;
	float edge = clamp(1.0 - dot(p, p) / (half_size * half_size * 1.9), 0.0, 1.0);
	float n = textureLod(noise_tex, p * 0.11 + 0.37, 0.0).r;
	float fold = textureLod(noise_tex, p * 0.31 + VERTEX.y * 0.05, 0.0).r;
	float heap = 0.04 + edge * (0.12 + 0.75 * n * n) + 0.22 * fold * sqrt(edge) + VERTEX.y * 0.035;
	// cada parte da lona cede em um momento
	float k = smoothstep(0.0, 1.0, clamp(fall * 1.5 - n * 0.5, 0.0, 1.0));
	VERTEX.y = mix(VERTEX.y, min(heap, VERTEX.y + 0.02), k);
	VERTEX.xz += (lean * 0.8 * sin(k * 3.14159) + lean * 0.35 * k) * step(0.1, edge);
	VERTEX.xz += (vec2(fold, n) - 0.5) * 0.7 * k * edge;
}

void fragment() {
	vec3 flat_n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(flat_n, VIEW) < 0.0) { flat_n = -flat_n; }
	NORMAL = normalize(mix(FRONT_FACING ? NORMAL : -NORMAL, flat_n, smoothstep(0.05, 0.4, fall)));
	ALBEDO = texture(skin, UV).rgb * COLOR.rgb; // a cor do vértice é a sombra dos cantos nos objetos de campo.gd; nos outros é branca
	ROUGHNESS = 0.95;
}
