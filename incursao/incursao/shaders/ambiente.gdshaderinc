// Luz ambiente da mata sem ler o céu nem reflexos: poupa 1 a 2 ms na placa integrada.
// Claro do alto, terroso de baixo. Usar com render_mode ambient_light_disabled, somando em EMISSION.
global uniform vec3 mata_tom; // hora e tempo: World.CLIMAS
vec3 mata_ambiente(vec3 cor, float sobe) {
	return cor * mata_tom * mix(vec3(0.26, 0.25, 0.19), vec3(0.50, 0.61, 0.62), sobe * 0.5 + 0.5);
}
