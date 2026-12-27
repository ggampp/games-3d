// Luz ambiente da mata sem ler o céu nem reflexos: poupa 1 a 2 ms na placa integrada.
// Claro do alto, terroso de baixo. Usar com render_mode ambient_light_disabled, somando em EMISSION.
global uniform vec3 mata_tom; // hora e tempo: World.CLIMAS
vec3 mata_ambiente(vec3 cor, float sobe) {
	return cor * mata_tom * mix(vec3(0.26, 0.25, 0.19), vec3(0.50, 0.61, 0.62), sobe * 0.5 + 0.5);
}

// Névoa da mata: rala no alto e densa rente ao chão, onde se junta em bancos que andam devagar.
// Substitui a do Godot, que não sabe ser densa só embaixo sem cobrir também os pés de quem joga.
// Os objetos comuns ficam com a do Godot, regulada para dar o mesmo na altura deles (Terrain._haze).
global uniform vec3 nevoa_cor;
global uniform vec3 nevoa_sol; // clarão do lado do sol
global uniform vec3 nevoa_rumo;
global uniform vec3 nevoa; // densidade geral, densidade rente ao chão, altura do banco em metros
global uniform float ceu_anda;
// `raio`: do olho até o ponto, no mundo. Folha, capim, casca e corpo a calculam por vértice, que sai mais barato.
vec4 mata_nevoa(vec3 raio, vec3 olho) {
	float d = length(raio);
	float k = raio.y / nevoa.z;
	float soma = abs(k) < 0.02 ? 1.0 : (1.0 - exp(-k)) / k; // média do banco ao longo do olhar
	vec2 at = olho.xz + raio.xz;
	float banco = 1.0 + 0.45 * sin(at.x * 0.085 + ceu_anda * 40.0) * sin(at.y * 0.11 - ceu_anda * 23.0);
	float quanto = 1.0 - exp(-max(d - 5.0, 0.0) * (nevoa.x + nevoa.y * banco * exp(-olho.y / nevoa.z) * soma));
	float sol = max(dot(raio, nevoa_rumo) / d, 0.0);
	sol *= sol;
	sol *= sol;
	return vec4(nevoa_cor + nevoa_sol * sol * sol, quanto);
}

// Mata molhada: só existe na variante do shader compilada com CHUVA (Terrain.shade).
#ifdef CHUVA
const float MOLHA = 0.74; // o molhado escurece a cor
// Claridade do céu que escorre na folha e na casca: mais forte de raspão e no que olha para cima.
vec3 mata_brilho(float cima, float frente, float liso) {
	float raspa = 1.0 - clamp(frente, 0.0, 1.0);
	return nevoa_cor * (0.05 + 0.8 * raspa * raspa * raspa) * smoothstep(0.05, 0.9, cima) * liso;
}
#else
const float MOLHA = 1.0;
vec3 mata_brilho(float cima, float frente, float liso) { return vec3(0.0); }
#endif
// Argolas dos pingos na poça e no rio: quanto inclinam a água.
vec2 mata_pingos(vec2 p, float t) {
	vec2 soma = vec2(0.0);
	for (int i = 0; i < 2; i++) {
		vec2 q = p * (2.6 + float(i) * 1.3) + float(i) * 7.3;
		vec2 id = floor(q);
		float a = fract(sin(dot(id, vec2(12.9, 78.2))) * 43758.5);
		float b = fract(a * 57.3);
		float idade = fract(t * 1.1 + a);
		vec2 d = fract(q) - 0.5 - (vec2(a, b) - 0.5) * 0.4;
		float r = length(d) + 0.001;
		float onda = r - idade * 0.34;
		soma += d / r * sin(onda * 70.0) * (1.0 - smoothstep(0.0, 0.07, abs(onda))) * (1.0 - idade);
	}
	return soma;
}

// Neve: só existe na variante do shader compilada com NEVE (Terrain.shade).
#ifdef NEVE
// Neve pousada: `cima` diz o quanto a superfície olha para o céu, e `grao` quebra a divisa.
global uniform float neve; // quanto há no clima, de 0 a 1: World.CLIMAS
vec3 mata_neve(vec3 cor, float cima, float grao) {
	return mix(cor, vec3(0.74, 0.79, 0.86), neve * smoothstep(0.35, 0.80, cima * 0.75 + grao * 0.45));
}
// Nas folhas ela se junta em punhados e deixa ver a textura de baixo.
vec3 mata_neve_folha(vec3 cor, float cima, float grao) {
	float claro = dot(cor, vec3(0.3, 0.6, 0.1));
	return mix(cor, vec3(0.62, 0.68, 0.76) * (0.35 + min(claro * 4.5, 0.65)), neve * 0.80 * smoothstep(0.30, 0.95, cima * 0.55 + grao * 0.60));
}
#else
vec3 mata_neve(vec3 cor, float cima, float grao) { return cor; }
vec3 mata_neve_folha(vec3 cor, float cima, float grao) { return cor; }
#endif
