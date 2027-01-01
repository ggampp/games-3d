shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled, ambient_light_disabled;
#include "res://shaders/ambiente.gdshaderinc"
#include "res://shaders/vento.gdshaderinc"
// Folhagem com foto recortada e vento. UV.y = quanto a parte balança; UV2 = lugar na foto;
// COLOR.rgb = tom, COLOR.a = 0 nas partes sem foto (galho, cipó, colmo).
uniform sampler2D skin : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 tint : source_color = vec3(0.2, 0.32, 0.08); // cor das folhas que se soltam (breakables.gd)
uniform vec3 tone = vec3(1.0);
uniform vec3 glow = vec3(0.65, 0.75, 0.30); // luz que atravessa a folha
uniform float sway = 0.12; // o quanto a ponta anda com o vento, em alturas da planta
uniform float pisa = 0.0; // 1 = mato rasteiro, que se afasta de quem passa
uniform float edge = 0.0; // 1 = some com o cartão visto de perfil, que pareceria uma lâmina
uniform float fixed_shade = -1.0; // tom da copa que está caindo; -1 = sorteado pelo lugar

#ifdef NEVE
varying float punhado; // onde a neve se junta
#endif
varying vec4 nevoa_aqui;
varying float perto; // mato rasteiro colado na câmera se desfaz, para não tapar a vista

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX = vento_folha(MODEL_MATRIX, VERTEX, w, UV.y, sway * length(MODEL_MATRIX[1].xyz) * 1.5, pisa, distance(w, CAMERA_POSITION_WORLD));
	float dice = fract(sin(dot(MODEL_MATRIX[3].xz, vec2(12.9, 78.2))) * 43758.5);
	float shade = fixed_shade < 0.0 ? 0.75 + 0.5 * dice : fixed_shade;
#ifdef NEVE
	punhado = 0.5 + 0.5 * sin(w.x * 2.3 + w.y * 1.7) * sin(w.z * 2.1 - w.y * 2.9);
#endif
	COLOR.rgb *= shade * mix(vec3(1.10, 1.0, 0.80), vec3(0.90, 1.0, 1.05), fract(dice * 7.0));
	nevoa_aqui = mata_nevoa(w - CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD);
	perto = mix(1.0, smoothstep(0.6, 2.1, distance(w, CAMERA_POSITION_WORLD)), pisa);
}

void fragment() {
	vec3 c = COLOR.rgb;
	if (COLOR.a > 0.5) {
		vec4 t = texture(skin, UV2);
		// de longe a foto encolhe e perderia as pontas: o corte afrouxa junto
		if (edge > 0.5) {
			vec3 flat_n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
			t.a *= smoothstep(0.03, 0.22, abs(dot(flat_n, VIEW)));
		}
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		vec2 passo = fwidth(UV2) * vec2(textureSize(skin, 0)); // o OpenGL dos celulares não diz o nível: a conta é esta
		float far = max(0.0, log2(max(max(passo.x, passo.y), 1.0)));
#else
		float far = max(0.0, textureQueryLod(skin, UV2).x);
#endif
		if (t.a * (1.0 + far * 0.30) < 0.45) { discard; }
		if (perto < 0.98 && fract(52.98 * fract(dot(floor(FRAGCOORD.xy), vec2(0.0671, 0.00584)))) > perto) { discard; }
		c *= t.rgb * tone;
	} else { // haste, cipó, estipe: anéis e manchas, para a vara lisa não parecer de plástico
		vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float anel = smoothstep(0.80, 1.0, sin(w.y * 27.0 + 0.8 * sin(w.x * 7.0 + w.z * 9.0)));
		float mancha = sin(w.y * 5.3 + w.x * 11.0) * sin(w.y * 8.7 - w.z * 13.0);
		c *= 0.98 - 0.24 * anel + 0.20 * mancha;
	}
#ifdef NEVE
	c = mata_neve_folha(c, abs((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y), punhado);
#endif
	c *= MOLHA;
	ALBEDO = c;
	BACKLIGHT = c * glow;
	ROUGHNESS = 0.6;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	float cima = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	EMISSION = mata_ambiente(c, cima) + mata_brilho(abs(cima), dot(NORMAL, VIEW), min(1.0, c.g * 6.0));
	FOG = nevoa_aqui;
}
