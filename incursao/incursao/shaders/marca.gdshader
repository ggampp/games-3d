shader_type spatial;
render_mode cull_disabled, depth_draw_never, ambient_light_disabled, shadows_disabled;
#include "res://shaders/ambiente.gdshaderinc"
// Marca de bala. Cada uma lê o seu quadro da folha (scripts/marcas.gd). O relevo traz a altura no alfa: o olhar
// anda por dentro dela, e o furo tem fundo de verdade quando se passa do lado.
// INSTANCE_CUSTOM: qual desenho, quanto afunda, quando nasceu, e quanto brilha de quente.
uniform sampler2D folha : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relevo : filter_linear_mipmap_anisotropic, repeat_disable, hint_normal;
global uniform float agora;
uniform int degraus = 8; // quantos passos o olhar dá para achar o fundo
const float LADO = 0.25;
varying flat vec2 canto;
varying flat float fundo;
varying flat float idade;
varying flat float quente;
varying vec4 nevoa_aqui;

void vertex() {
	float i = floor(INSTANCE_CUSTOM.x + 0.5);
	canto = vec2(mod(i, 4.0), floor(i / 4.0)) * LADO;
	fundo = INSTANCE_CUSTOM.y;
	idade = agora - INSTANCE_CUSTOM.z;
	quente = INSTANCE_CUSTOM.w;
	nevoa_aqui = mata_nevoa((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD);
}

vec2 na_folha(vec2 uv) { return canto + clamp(uv, vec2(0.012), vec2(0.988)) * LADO; }

void fragment() {
	vec2 dx = dFdx(UV) * LADO;
	vec2 dy = dFdy(UV) * LADO;
	vec3 olho = normalize(vec3(dot(VIEW, normalize(TANGENT)), dot(VIEW, normalize(BINORMAL)), dot(VIEW, normalize(NORMAL))));
	vec2 uv = UV;
	float perto = 1.0 - smoothstep(4.0, 9.0, length(VERTEX));
	if (degraus > 0 && perto > 0.0 && fundo > 0.0) { // desce em degraus até encostar no fundo
		vec2 passo = vec2(olho.x, -olho.y) / max(olho.z, 0.30) * fundo * perto / float(degraus);
		float nivel = 1.0;
		for (int k = 0; k < degraus; k++) {
			if (textureGrad(relevo, na_folha(uv), dx, dy).a >= nivel) { break; }
			uv -= passo;
			nivel -= 1.0 / float(degraus);
		}
	}
	vec4 c = textureGrad(folha, na_folha(uv), dx, dy);
	vec4 r = textureGrad(relevo, na_folha(uv), dx, dy);
	float borda = textureGrad(folha, na_folha(UV), dx, dy).a;
	ALBEDO = c.rgb * COLOR.rgb;
	ALPHA = min(c.a, borda);
	vec3 n = vec3(r.xy * 2.0 - 1.0, 0.0);
	n.z = sqrt(max(0.0, 1.0 - dot(n.xy, n.xy)));
	vec3 t = normalize(TANGENT), b = normalize(BINORMAL), nn = normalize(NORMAL);
	NORMAL = normalize(t * n.x + b * n.y + nn * n.z);
	float metal = quente > 0.0 ? smoothstep(0.35, 0.65, dot(c.rgb, vec3(0.33))) : 0.0;
	ROUGHNESS = mix(0.95, 0.38, metal);
	SPECULAR = mix(0.15, 0.8, metal);
	float fundura = mix(0.25, 1.0, r.a); // no fundo do furo chega menos luz
	float cima = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	EMISSION = mata_ambiente(ALBEDO, cima) * fundura;
	// metal recém-furado sai em brasa e apaga em meio segundo
	EMISSION += vec3(1.0, 0.32, 0.06) * quente * 2.2 * exp(-max(idade, 0.0) * 7.0) * smoothstep(0.45, 0.10, distance(UV, vec2(0.5)));
	FOG = nevoa_aqui;
}
