shader_type sky;
// Céu com nuvens, para qualquer clima (temas/comum/climas.gd). Perto do horizonte ele tem a mesma
// cor da névoa que cobre a mata ao longe, com o mesmo clarão do lado do sol: ver ambiente.gdshaderinc.
// As nuvens andam por `ceu_anda`, não por TIME: com TIME o Godot refaz os reflexos a cada quadro.
global uniform float ceu_anda;
global uniform vec3 nevoa_cor;
global uniform vec3 nevoa_sol;
global uniform vec3 nevoa_rumo;
uniform sampler2D nuvem : filter_linear_mipmap, repeat_enable;
uniform vec3 alto : source_color;
uniform vec3 baixo : source_color;
uniform vec3 terra : source_color;
uniform vec3 clara : source_color; // lado da nuvem virado para o sol
uniform vec3 escura : source_color; // barriga da nuvem
uniform float cobre = 0.5; // quanto do céu as nuvens tapam, de 0 a 1
uniform float veu = 0.1; // névoa no alto; no horizonte ela é sempre total
uniform float estrelas = 0.0;
uniform vec3 sol; // de onde vem a luz
uniform float serra = 0.0; // altura das montanhas no horizonte (chave "ridge" do tema); 0 = não há
uniform vec3 sol_cor;

void sky() {
	vec3 d = EYEDIR;
	float y = max(d.y, 0.0);
	vec3 c = mix(baixo, alto, 1.0 - pow(1.0 - y, 2.6));
	float to_sun = max(dot(d, sol), 0.0);
	float tapa = cobre * 0.8;
	if (AT_CUBEMAP_PASS) { // reflexo: a média basta
		c = mix(c, mix(escura, clara, 0.5), tapa);
	} else if (d.y > 0.0) {
		vec2 at = d.xz / (y + 0.16);
		vec2 vento = vec2(ceu_anda, ceu_anda * 0.4);
		float big = texture(nuvem, at * 0.085 + vento).r;
		float fine = texture(nuvem, at * 0.27 + vento * 2.1 + 0.37).r;
		float n = big * 0.68 + fine * 0.32;
		float fio = 1.0 - cobre;
		tapa = smoothstep(fio - 0.10, fio + 0.16, n);
		// relevo: compara com um ponto mais para o lado do sol
		float ahead = texture(nuvem, at * 0.085 + vento + normalize(sol.xz + 0.001) * 0.022).r;
		float lit = clamp(0.45 + (big - ahead) * 3.2 + (fine - 0.5) * 0.7 - smoothstep(fio, fio + 0.55, n) * 0.35, 0.0, 1.0);
		if (estrelas > 0.0) {
			vec2 g = at * 46.0;
			vec2 id = floor(g);
			float luck = fract(sin(dot(id, vec2(12.9, 78.2))) * 43758.5);
			float pt = 1.0 - smoothstep(0.02, 0.12, length(fract(g) - 0.5));
			c += estrelas * pt * step(0.965, luck) * (luck - 0.95) * 14.0;
		}
		vec3 cloud = mix(escura, clara, lit) + sol_cor * pow(to_sun, 10.0) * 0.30 * (1.0 - 0.6 * tapa);
		c += sol_cor * (pow(to_sun, 24.0) * 0.35 + smoothstep(0.9990, 0.9996, to_sun) * 2.0);
		c = mix(c, cloud, tapa);
	}
	vec3 haze = nevoa_cor + nevoa_sol * pow(max(dot(d, nevoa_rumo), 0.0), 8.0);
	c = mix(c, haze, max(veu, exp(-y * 7.0)));
	if (serra > 0.0 && d.y < serra * 1.2 && !AT_CUBEMAP_PASS) { // duas linhas de montanhas, a de trás mais apagada
		float a = atan(d.z, d.x) / TAU;
		float longe = serra * (0.42 + 0.62 * texture(nuvem, vec2(a * 3.0, 0.21)).r + 0.10 * texture(nuvem, vec2(a * 19.0, 0.63)).r);
		float perto = serra * (0.10 + 0.62 * texture(nuvem, vec2(a * 5.0 + 0.4, 0.77)).r + 0.06 * texture(nuvem, vec2(a * 31.0, 0.13)).r);
		vec3 pedra = mix(alto * 0.45, terra, 0.35);
		c = mix(c, mix(haze, pedra, 0.30), smoothstep(longe + 0.003, longe - 0.003, d.y));
		c = mix(c, mix(haze, pedra, 0.52), smoothstep(perto + 0.003, perto - 0.003, d.y));
	}
	COLOR = d.y < 0.0 ? mix(haze, terra, smoothstep(0.0, 0.25, -d.y)) : c;
}
