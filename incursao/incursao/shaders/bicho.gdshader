shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "res://shaders/ambiente.gdshaderinc"
// Animais: o movimento é todo aqui, a partir das partes marcadas na cor de cada vértice
// (ver models/fontes/fauna/bichos.py). `kind`: 0 quatro patas, 1 ave pousada, 2 ave voando, 3 sapo.
uniform sampler2D skin : source_color, filter_linear_mipmap;
uniform int kind = 0;
uniform vec3 hip; // altura do quadril, z da frente, z de trás
uniform vec2 neck; // altura e z
uniform vec2 rump; // raiz da cauda: altura e z
uniform vec2 wing; // ombro: x e altura
uniform float phase = 0.0; // passada ou batida de asa, em radianos
uniform float stride = 0.0; // abertura das patas, em radianos
uniform float bound = 0.0; // 0 passo cruzado, 1 galope: frente junta, trás junta
uniform float leap = 0.0; // salto: frente esticada para a frente, trás para trás
uniform float paw = 0.0; // patas da frente erguidas (comer) ou cavando
uniform vec2 head; // inclinação e giro da cabeça
uniform vec2 tail; // cauda: subida e balanço
uniform float flap = 0.0; // amplitude da asa
uniform float fold = 0.0; // asa recolhida
uniform float wet = 0.0;

vec3 pitch_at(vec3 v, vec2 at, float a) { // gira em torno de um eixo lateral
	float c = cos(a), s = sin(a);
	vec2 d = vec2(v.z, v.y) - vec2(at.y, at.x);
	return vec3(v.x, at.x + d.y * c - d.x * s, at.y + d.x * c + d.y * s);
}

varying vec4 nevoa_aqui;

void vertex() {
	vec4 part = COLOR;
	vec3 v = VERTEX;
	if (kind == 2) {
		float s = part.r < 0.5 ? -1.0 : 1.0;
		float w = part.g;
		// a ponta atrasa em relação ao ombro; na subida a asa dobra
		float a = flap * sin(phase - w * 0.9) - fold * 0.9 * w;
		vec2 d = vec2(abs(v.x) - wing.x, v.y - wing.y);
		float k = smoothstep(0.0, 0.12, w);
		float ca = cos(a * k), sa = sin(a * k);
		if (w > 0.0) {
			v.x = s * (wing.x + d.x * ca - d.y * sa);
			v.y = wing.y + d.x * sa + d.y * ca;
		}
		v.y += part.b * tail.x * abs(v.z) * 0.6;
	} else {
		int leg = int(part.r * 4.0);
		bool front = leg < 2;
		if (kind == 0 || kind == 3) {
			float cross_ = (leg == 0 || leg == 3) ? 0.0 : PI;
			float gallop = (front ? 0.0 : PI * 0.85) + (leg == 1 || leg == 3 ? 0.35 : 0.0);
			float ph = phase + mix(cross_, gallop, bound);
			float a = stride * sin(ph) + leap * (front ? 0.95 : -0.95);
			if (front) { a += paw * (0.9 + 0.35 * sin(phase * 2.0 + (leg == 0 ? 0.0 : PI))); }
			vec2 pivot = vec2(hip.x, front ? hip.y : hip.z);
			v = mix(v, pitch_at(v, pivot, a), part.g);
			v.y += part.g * stride * 0.35 * max(0.0, cos(ph)) * hip.x * (1.0 - leap); // o pé levanta quando avança
			if (kind == 3) { v.z += part.g * leap * (front ? -0.010 : 0.022); v.y -= part.g * leap * 0.006; }
		}
		// cauda: curva que cresce até a ponta
		float t = part.b;
		if (kind == 0 && t > 0.0) {
			float l = v.z - rump.y;
			v.x += sin(tail.y + t * 1.6) * t * t * hip.x * 0.22;
			v = mix(v, pitch_at(v, rump, -tail.x * (0.4 + 0.6 * t)), min(1.0, t * 4.0));
		}
		float h = part.a;
		if (h > 0.0) {
			v = mix(v, pitch_at(v, neck, -head.x), h);
			float c = cos(head.y * h), s = sin(head.y * h);
			vec2 d = vec2(v.x, v.z - neck.y);
			v.xz = vec2(d.x * c + d.y * s, neck.y - d.x * s + d.y * c);
		}
	}
	VERTEX = v;
	nevoa_aqui = mata_nevoa((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD);
}

void fragment() {
	ALBEDO = texture(skin, UV).rgb * 0.92;
	ROUGHNESS = mix(0.85, 0.25, wet);
	SPECULAR = mix(0.2, 0.6, wet);
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	EMISSION = mata_ambiente(ALBEDO, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
	FOG = nevoa_aqui;
}
