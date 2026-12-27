shader_type particles;
// Pingos que estouram no chão em volta da câmera, na altura do terreno ou da água.
uniform sampler2D relevo : filter_linear, repeat_disable; // alturas, um ponto por metro
uniform vec2 map_min = vec2(-90.0, -130.0);
uniform vec2 map_size = vec2(180.0, 260.0);
uniform float raio = 11.0;
uniform float agua = -0.85;

uint hash(uint x) {
	x = ((x >> 16u) ^ x) * 0x45d9f3bu;
	x = ((x >> 16u) ^ x) * 0x45d9f3bu;
	return (x >> 16u) ^ x;
}
float dado(uint n) { return float(hash(n)) / 4294967295.0; }

void start() {
	uint n = NUMBER + RANDOM_SEED;
	float a = dado(n) * TAU;
	vec2 p = EMISSION_TRANSFORM[3].xz + vec2(cos(a), sin(a)) * sqrt(dado(n + 7919u)) * raio;
	float y = max(textureLod(relevo, (p - map_min + 0.5) / (map_size + 1.0), 0.0).r, agua);
	float s = 0.6 + 0.8 * dado(n + 104729u);
	TRANSFORM = mat4(vec4(s, 0.0, 0.0, 0.0), vec4(0.0, s, 0.0, 0.0), vec4(0.0, 0.0, s, 0.0), vec4(p.x, y, p.y, 1.0));
	CUSTOM = vec4(0.0);
}

void process() { CUSTOM.y += DELTA / LIFETIME; }
