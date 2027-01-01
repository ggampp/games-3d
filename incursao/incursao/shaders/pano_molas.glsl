#[compute]
#version 450
// Pano com molas, para todos os panos de uma vez. Cada pano ocupa um quadro de 32 x 32 pontos em uma
// folha de 8 quadros por linha. Quem prepara os dados e chama os passos é scripts/panos.gd.
//   passo 0: vento, peso e inércia dizem para onde o ponto quer ir
//   passo 1: as molas puxam os vizinhos de volta e nada entra em gente, esteio, caixa ou chão
//   passo 2: o mesmo, na última correção, com atrito e olhando também o meio de cada malha
// A ideia veio do NeDO (Neural Deformable Optimizer): poucas correções pequenas por quadro, e cada ponto só
// anda até onde ainda não atravessa nada. Aqui, em vez da rede neural, as correções são contas de mola.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(rgba32f, set = 0, binding = 0) uniform restrict readonly image2D de;    // xyz lugar, w 1 se existe
layout(rgba32f, set = 0, binding = 1) uniform restrict writeonly image2D para;
layout(rgba32f, set = 0, binding = 2) uniform restrict image2D antes;          // lugar no começo do passo; w atrito
layout(rgba32f, set = 0, binding = 3) uniform restrict readonly image2D preso; // xyz onde amarra, w folga da corda (-1 solto)
layout(rgba32f, set = 0, binding = 4) uniform restrict readonly image2D guia;  // xy ponto preso mais perto (na folha), z distância, w peso do ponto
layout(set = 0, binding = 5) uniform sampler2D manchas;

struct Pano {
	vec4 malha;   // colunas, linhas, distância entre colunas, entre linhas
	vec4 tecido;  // kg por m², dobra (0 mole, 1 duro), resistência ao ar, quanto o ar passa pelo pano
	vec4 toca;    // primeiro corpo, quantos, chão ligado, 1 se está acordado
	vec4 chao;    // altura do chão, -, -, -
};
struct Corpo {
	vec4 a;       // cápsula: ponta e raio. caixa: centro e -1
	vec4 b;       // cápsula: outra ponta e atrito. caixa: meio tamanho e atrito
	vec4 va;      // quanto a ponta `a` anda por segundo; na caixa, o giro (quatérnio)
	vec4 vb;
};
layout(set = 0, binding = 6, std430) restrict readonly buffer Panos { Pano pano[]; };
layout(set = 0, binding = 7, std430) restrict readonly buffer Corpos { Corpo corpo[]; };

layout(push_constant, std430) uniform Passo {
	vec4 vento;   // o mesmo do capim: rumo x e z, força, metros que as manchas andaram
	vec4 rotor;   // helicóptero: x, z, raio e força
	float h;      // segundos deste passo
	float agora;
	int parte;    // qual dos passos do quadro
	float aperta; // quanto da correção vale: menos no começo, para não tremer
	vec4 tempo;   // x: segundos que faltam para o fim do quadro; os corpos ainda não chegaram lá
} q;

layout(constant_id = 0) const int MODO = 0; // cada etapa vira um programa só dela: junto, a placa integrada gasta o triplo
const int LADO = 32;
const float PELE = 0.018; // distância que o pano guarda dos corpos

vec3 vento_aqui(vec3 p) {
	// a mancha clara é a rajada, a mesma que deita o capim em shaders/vento.gdshaderinc
	float mancha = textureLod(manchas, (p.xz - q.vento.xy * q.vento.w) * 0.015, 0.0).r;
	float onda = smoothstep(0.36, 0.68, mancha);
	float forca = q.vento.z * (0.7 + 3.9 * onda); // metros por segundo
	// redemoinhos de meio metro a dois metros, levados pelo vento: são eles que fazem o pano bater
	vec2 leva = (p.xz - q.vento.xy * q.agora * (2.0 + 0.75 * forca));
	float a = textureLod(manchas, leva * 0.083 + p.y * 0.031, 0.0).r - 0.5;
	float b = textureLod(manchas, leva.yx * 0.19 + vec2(0.37, p.y * 0.12), 0.0).r - 0.5;
	float c = textureLod(manchas, leva * 0.41 + vec2(p.y * 0.23, 0.71), 0.0).r - 0.5;
	vec2 lado = vec2(-q.vento.y, q.vento.x);
	vec3 v = vec3(0.0);
	v.xz = q.vento.xy * forca * (1.0 + 0.9 * a + 0.5 * c) + lado * forca * (1.1 * b + 0.6 * c);
	v.y = forca * (0.55 * a + 0.45 * b);
	v.xz *= clamp(0.45 + 0.28 * (p.y), 0.45, 1.25); // rente ao chão venta menos
	if (q.rotor.w > 0.0) {
		vec2 r = p.xz - q.rotor.xy;
		float longe = length(r);
		float k = q.rotor.w * (1.0 - smoothstep(0.25, 1.0, longe / q.rotor.z));
		v.xz += r / (longe + 0.6) * k * (11.0 + 4.0 * sin(q.agora * 15.0 - longe * 1.7));
		v.y -= 5.0 * k;
	}
	return v;
}

// ponto mais perto dentro de um corpo e para que lado sair; devolve a distância até a pele
float fora(Corpo c, vec3 p, out vec3 n, out vec3 anda) {
	if (c.a.w < 0.0) { // caixa girada
		vec4 g = c.va;
		vec3 l = p - c.a.xyz;
		l = l + 2.0 * cross(-g.xyz, cross(-g.xyz, l) + g.w * l);
		vec3 d = abs(l) - c.b.xyz;
		vec3 s = mix(vec3(-1.0), vec3(1.0), greaterThanEqual(l, vec3(0.0)));
		vec3 m;
		float dist;
		if (max(d.x, max(d.y, d.z)) > 0.0) {
			vec3 e = max(d, 0.0);
			dist = length(e);
			m = s * e / max(dist, 1e-6);
		} else if (d.y > d.x - 0.05 && d.y > d.z - 0.05) { // por dentro, prefere sair por cima
			dist = d.y; m = vec3(0.0, s.y, 0.0);
		} else if (d.x > d.z) {
			dist = d.x; m = vec3(s.x, 0.0, 0.0);
		} else {
			dist = d.z; m = vec3(0.0, 0.0, s.z);
		}
		n = m + 2.0 * cross(g.xyz, cross(g.xyz, m) + g.w * m);
		anda = vec3(0.0);
		return dist;
	}
	if (c.va.w > 0.5) { // caibro ou cumeeira: o pano só pode estar por cima, e nunca escorrega para dentro
		vec3 cima = c.vb.xyz;
		vec3 eixo = c.b.xyz - c.a.xyz;
		vec3 d = p - c.a.xyz;
		d -= eixo * clamp(dot(d, eixo) / max(dot(eixo, eixo), 1e-6), 0.0, 1.0);
		float h = dot(d, cima);
		n = cima;
		anda = vec3(0.0);
		return length(d - cima * h) < 0.11 && h > -1.2 ? h - c.a.w : 9.0;
	}
	vec3 a = c.a.xyz - c.va.xyz * q.tempo.x;
	vec3 ab = c.b.xyz - c.vb.xyz * q.tempo.x - a;
	float t = clamp(dot(p - a, ab) / max(dot(ab, ab), 1e-6), 0.0, 1.0);
	vec3 d = p - (a + ab * t);
	float l = length(d);
	n = l > 1e-5 ? d / l : vec3(0.0, 1.0, 0.0);
	anda = mix(c.va.xyz, c.vb.xyz, t);
	return l - c.a.w;
}

void main() {
	ivec2 id = ivec2(gl_GlobalInvocationID.xy);
	ivec2 quadro = id / LADO;
	ivec2 k = id - quadro * LADO;
	int qual = quadro.y * 8 + quadro.x;
	if (qual >= int(q.tempo.y)) return;
	Pano o = pano[qual];
	if (o.toca.w < 0.5) return; // longe ou fora da vista: dorme como estava
	float h = q.h;
	ivec2 n = ivec2(o.malha.xy);
	if (k.x >= n.x || k.y >= n.y) return;
	ivec2 base = quadro * LADO;
	vec4 eu = imageLoad(de, id);
	vec4 no = imageLoad(preso, id);
	vec4 g = imageLoad(guia, id);

	if (MODO == 0) {
		vec4 a = imageLoad(antes, id);
		vec3 v = (eu.xyz - a.xyz) / h;
		// normal pelos vizinhos
		vec3 e = imageLoad(de, base + ivec2(min(k.x + 1, n.x - 1), k.y)).xyz - imageLoad(de, base + ivec2(max(k.x - 1, 0), k.y)).xyz;
		vec3 f = imageLoad(de, base + ivec2(k.x, min(k.y + 1, n.y - 1))).xyz - imageLoad(de, base + ivec2(k.x, max(k.y - 1, 0))).xyz;
		vec3 nn = cross(e, f);
		nn = length(nn) > 1e-8 ? normalize(nn) : vec3(0.0, 1.0, 0.0);
		vec3 rel = vento_aqui(eu.xyz) - v;
		float bate = dot(rel, nn);
		float ar = 0.5 * 1.2 * o.tecido.z * (1.0 - o.tecido.w);
		vec3 puxa = nn * bate * abs(bate) * ar + (rel - nn * bate) * length(rel) * 0.035 * ar;
		vec3 ac = puxa / (o.tecido.x * g.w);
		float m = length(ac);
		if (m > 160.0) ac *= 160.0 / m;
		ac.y -= 9.81;
		v = v * exp(-0.55 * h) + ac * h;
		float vm = length(v);
		if (vm > 14.0) v *= 14.0 / vm;
		vec3 vai = eu.xyz + v * h;
		if (no.w == 0.0) vai = no.xyz;
		imageStore(antes, id, vec4(eu.xyz, 0.0));
		imageStore(para, id, vec4(vai, 1.0));
		return;
	}

	vec3 p = eu.xyz;
	if (no.w == 0.0) { // preso no lugar
		imageStore(para, id, vec4(no.xyz, 1.0));
		return;
	}
	// molas: 4 vizinhos seguram o tamanho, 4 em diagonal seguram o esquadro, 4 de dois em dois seguram a dobra
	const ivec2 VIZ[12] = ivec2[12](ivec2(1, 0), ivec2(-1, 0), ivec2(0, 1), ivec2(0, -1), ivec2(1, 1), ivec2(-1, 1), ivec2(1, -1), ivec2(-1, -1),
		ivec2(2, 0), ivec2(-2, 0), ivec2(0, 2), ivec2(0, -2));
	vec3 soma = vec3(0.0);
	float peso = 0.0;
	for (int i = 0; i < 12; i++) {
		ivec2 w = k + VIZ[i];
		if (w.x < 0 || w.y < 0 || w.x >= n.x || w.y >= n.y) continue;
		vec3 d = imageLoad(de, base + w).xyz - p;
		float l = length(d);
		float r = length(vec2(VIZ[i]) * o.malha.zw);
		float dif = l - r;
		float forte = i < 4 ? 1.0 : (i < 8 ? 0.45 : o.tecido.y);
		if (dif < 0.0) forte *= i < 4 ? 0.55 : (i < 8 ? 0.25 : 1.0); // pano não empurra: amassa
		bool fixo = imageLoad(preso, base + w).w == 0.0;
		float meio = fixo ? 1.0 : 0.5;
		soma += d / max(l, 1e-6) * dif * meio * forte;
		peso += forte > 0.0 ? (i < 4 ? 1.0 : forte) : 0.0;
	}
	if (peso > 0.0) p += soma / peso * 1.7 * q.aperta;
	// o ponto não se afasta do lugar preso mais do que o pano tem de comprimento: sem isto, ele estica como borracha
	if (g.z > 0.0) {
		vec3 onde = imageLoad(de, ivec2(g.xy)).xyz;
		vec3 d = p - onde;
		float l = length(d);
		if (l > g.z) p = onde + d * (g.z / l);
	}
	if (no.w > 0.0) { // amarrado com corda: pode ir até onde ela deixa
		vec3 d = p - no.xyz;
		float l = length(d);
		if (l > no.w) p = no.xyz + d * (no.w / l);
	}
	// nada entra em nada: primeiro limita o passo, depois empurra para fora
	vec4 a = imageLoad(antes, id);
	float atrito = a.w;
	vec3 leva = vec3(0.0);
	int toques = MODO == 2 ? int(o.toca.y) : 0; // colidir em toda correção custava três vezes mais e não mudava o resultado
	bool perto = false;
	for (int j = 0; j < (MODO == 2 ? 2 * toques : toques); j++) { // na última correção, duas varreduras: sair de um não pode ser entrar em outro
		int i = j % toques;
		Corpo c = corpo[int(o.toca.x) + i];
		vec3 nn, anda;
		float dist = fora(c, p, nn, anda);
		perto = perto || dist < 0.20;
		if (dist < PELE) {
			// se neste passo ele ia sair pelo outro lado, volta pelo lado em que estava
			vec3 n0, x;
			float d0 = fora(c, a.xyz, n0, x);
			if (d0 > 0.0 && dot(n0, nn) < 0.0) {
				nn = n0;
				p = a.xyz + anda * h;
				dist = fora(c, p, nn, anda);
			}
			p += nn * (PELE - dist);
			// atrito: o pano acompanha um pouco quem esbarra nele
			vec3 dp = p - a.xyz - anda * h;
			dp -= nn * dot(dp, nn);
			if (MODO == 2 && j < toques) p -= dp * min(1.0, c.b.w); // uma vez por passo: em todas, o pano gruda
			atrito = 1.0;
		}
	}
	// o meio de cada malha também não entra: sem isto, uma cabeça passa entre dois pontos
	for (int i = 0; i < 8 && perto && MODO == 2; i++) {
		ivec2 w = k + VIZ[i];
		if (w.x < 0 || w.y < 0 || w.x >= n.x || w.y >= n.y) continue;
		vec3 v = imageLoad(de, base + w).xyz;
		for (int j = 0; j < toques; j++) {
			Corpo c = corpo[int(o.toca.x) + j];
			vec3 nn, anda, n0, x;
			float dist = fora(c, (p + v) * 0.5, nn, anda);
			if (dist < 0.004) {
				fora(c, p, n0, x); // cada ponta sai para o seu lado
				p += normalize(nn + n0 * 0.5) * (0.004 - dist);
			}
		}
	}
	if (o.toca.z > 0.0 && p.y < o.chao.x + PELE) {
		p.y = o.chao.x + PELE;
		p.xz = mix(p.xz, a.xz, 0.55);
	}
	imageStore(para, id, vec4(p, 1.0));
}
