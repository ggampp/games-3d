// Vento e passos, para tudo que tem folha. Quem escreve estes valores é scripts/vento.gd.
// O vento é um desenho de manchas que caminha por cima do campo: onde passa a mancha clara a folha
// deita, e sai a onda. Por cima disso, cada folha balança no próprio ritmo.
global uniform sampler2D vento_manchas : filter_linear_mipmap, repeat_enable;
global uniform vec4 vento; // rumo em x e z, força, e quantos metros as manchas já andaram
global uniform float agora; // relógio, em segundos
// Mapa de quem passou, que se repete a cada 44,8 m: RG = para onde a folha foi empurrada e quanto,
// B = quando, A = peso de quem passou (veículo segura a folha no chão por mais tempo).
global uniform sampler2D pisado : filter_linear, repeat_enable;
global uniform vec4 rotor; // helicóptero: x, z, raio do sopro e força
const float PISADO_LADO = 44.8;

// Quanto a ponta da folha se desloca no plano, em x e z do mundo. `ritmo`, de 0 a 1, é o de cada folha.
vec2 vento_em(vec2 p, float ritmo) {
	float mancha = textureLod(vento_manchas, (p - vento.xy * vento.w) * 0.015, 0.0).r;
	float onda = smoothstep(0.36, 0.68, mancha);
	float forca = vento.z * (0.22 + 1.05 * onda);
	float fase = ritmo * 43.0 + dot(p, vec2(0.7, 0.5));
	float vai = sin(agora * (1.5 + 1.3 * ritmo) + fase);
	float treme = sin(agora * (4.6 + 3.1 * ritmo) + fase * 1.7);
	vec2 lado = vec2(-vento.y, vento.x);
	vec2 d = vento.xy * forca * (0.75 + 0.30 * vai + 0.12 * treme) + lado * (0.20 * vai - 0.13 * treme) * forca;
	if (rotor.w > 0.0) {
		vec2 r = p - rotor.xy;
		float longe = length(r);
		float k = rotor.w * (1.0 - smoothstep(0.25, 1.0, longe / rotor.z));
		d += r / (longe + 0.6) * k * (3.0 + 1.3 * sin(agora * 15.0 - longe * 1.7 + ritmo * 5.0));
	}
	return d;
}

// Empurrão de quem passou: xy = para onde, z = quanto a folha está deitada, de 0 a 1.
// Depois que a pessoa sai, a folha volta como mola: passa um pouco do lugar e assenta.
vec3 pisado_em(vec2 p, float memoria) {
	vec4 t = textureLod(pisado, p / PISADO_LADO, 0.0);
	float idade = max(0.0, agora - t.z - 0.12 * t.w) / (max(t.w, 0.2) * memoria);
	float solta = exp(-1.7 * idade) * cos(min(5.2 * idade, 30.0));
	return vec3(t.xy * solta, min(1.0, length(t.xy) * max(0.0, solta)));
}

// Leva um deslocamento do mundo para o espaço da cópia, que pode estar girada e esticada.
vec3 vento_local(mat4 modelo, vec3 d) {
	mat3 m = mat3(modelo);
	return vec3(dot(m[0], d) / dot(m[0], m[0]), dot(m[1], d) / dot(m[1], m[1]), dot(m[2], d) / dot(m[2], m[2]));
}

// Curva a folha: `alto` é o quanto a parte balança, `leve` a amplitude em metros e `pisa` 1 no mato rasteiro.
// `longe` é a distância da câmera: além de 24 m o mapa de quem passou não vale, e nem é lido.
vec3 vento_folha(mat4 modelo, vec3 v, vec3 w, float alto, float leve, float pisa, float longe) {
	float ritmo = fract(sin(dot(modelo[3].xz, vec2(41.3, 17.9))) * 9137.7 + v.x * 0.31 + v.z * 0.23);
	vec3 d = vec3(0.0);
	d.xz = vento_em(w.xz, ritmo) * leve * alto;
	float pe = w.y - modelo[3].y; // altura sobre a raiz
	if (pisa > 0.5) {
		alto *= 0.4 + 0.6 * alto; // dobra mais na ponta
		d.xz *= 1.6 * (0.4 + 0.6 * alto);
		if (longe < 24.0) {
			vec3 passo = pisado_em(w.xz, 1.0);
			d.xz += passo.xy * alto * min(0.75, 0.25 + 0.45 * pe);
			d.y -= passo.z * alto * max(pe, 0.0) * 0.55;
		}
		d.y -= min(dot(d.xz, d.xz) * 0.5 / max(pe, 0.25), max(pe, 0.0) * 0.6); // a folha não estica: quem deita, baixa
	}
	return v + vento_local(modelo, d);
}
