shader_type spatial;
#include "res://shaders/ambiente.gdshaderinc"
// Chão da mata: folhiço e musgo, com terra batida nas trilhas (mapa de máscara), rocha onde o
// morro é íngreme e cascalho nas estradas.
// Máscara: R = terra batida; G = lado e distância do meio da trilha, onde a água cava um sulco; B = estrada.
// Texturas *_n: R e G = relevo, B = altura, que decide qual material aparece na divisa.
uniform sampler2D path_mask : filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D folhico : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D folhico_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D musgo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D musgo_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D lama : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lama_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D rocha : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rocha_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D cascalho : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cascalho_n : filter_linear_mipmap, repeat_enable;
uniform vec3 tom = vec3(1.0); // cor do tema sobre o chão e sobre o musgo
uniform vec3 tom_musgo = vec3(1.0);
uniform float wet = 1.0; // 0 = sem poças
uniform float argila = 0.0; // 1 = o que aflora na rampa é barro, em camadas deitadas, e não rocha
uniform float folhas = 0.0; // 1 = debaixo de copa fechada: só folhiço, quase sem musgo
uniform vec3 barro = vec3(1.0); // cor por cima da terra batida: areia, terra ocre de garimpo
uniform vec3 leito = vec3(1.0); // cor do fundo do rio
uniform vec2 map_min = vec2(-90.0, -130.0); // canto e tamanho do que a máscara cobre
uniform vec2 map_size = vec2(180.0, 260.0);
varying vec3 wpos;
varying vec3 wn;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
}

void fragment() {
	vec2 at = wn.y > 0.5 ? wpos.xz : vec2(wpos.x + wpos.z, wpos.y); // barranco do rio
	float n1 = texture(noise_tex, wpos.xz * 0.035).r;
	float n2 = texture(noise_tex, wpos.xz * 0.21 + 0.3).r;
	float n0 = texture(noise_tex, wpos.zx * 0.0047 + 0.17).r; // manchas de 200 m: visto de longe, o chão não se repete
	vec3 trail = texture(path_mask, (wpos.xz - map_min) / map_size).rgb;
	float path = trail.r;
	// cada material com seu tamanho e giro, para a repetição não alinhar
	vec2 ua = at * 0.36;
	vec2 ub = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * at * 0.44;
	vec2 uc = mat2(vec2(0.94, -0.34), vec2(0.34, 0.94)) * at * 0.31;
	vec3 na = texture(folhico_n, ua).rgb;
	vec3 nb = texture(musgo_n, ub).rgb;
	float green = smoothstep(0.35, 0.65, 0.5 + (n1 * 0.50 + n2 * 0.40 + n0 * 0.60 - 0.75) * 2.4 + (nb.b - na.b) * 0.35) * (1.0 - folhas);
	vec3 soil = mix(texture(folhico, ua).rgb * 0.80, texture(musgo, ub).rgb * 0.85 * tom_musgo, green);
	vec3 bump = mix(na, nb, green);
	// barranco: a terra aparece onde a folha não para; na beira do rio, tudo é lodo molhado
	float steep = smoothstep(0.93, 0.80, wn.y) * step(0.5, wn.y);
	float soaked = smoothstep(-0.45, -0.85, wpos.y) * step(0.5, wn.y);
	// rocha: aflora nas rampas mais fortes, primeiro pelas saliências dela
	float crag = smoothstep(0.925, 0.872, wn.y) * step(0.5, wn.y) * (1.0 - soaked * (1.0 - argila));
	float stone = 0.0;
	vec2 ur = mat2(vec2(0.97, 0.26), vec2(-0.26, 0.97)) * at * 0.23;
	if (argila > 0.5) { ur = vec2((abs(wn.x) > abs(wn.z) ? wpos.z : wpos.x) * 0.27, -wpos.y * 0.52 + n1 * 0.25); }
	vec2 rx = dFdx(ur);
	vec2 ry = dFdy(ur);
	if (crag > 0.02) {
		vec3 nr = textureGrad(rocha_n, ur, rx, ry).rgb;
		stone = smoothstep(0.34, 0.60, crag * 0.9 + (nr.b - bump.b) * 0.45 + (n2 - 0.5) * 0.4 - path);
		soil = mix(soil, textureGrad(rocha, ur, rx, ry).rgb * mix(0.95, 0.70, green * 0.5) * mix(vec3(1.0), barro, argila * 0.6), stone);
		bump = mix(bump, nr, stone);
	}
	float bare = max(path, steep * 0.75 * (1.0 - stone));
	vec3 nc = vec3(0.5);
	float mud = 0.0;
	vec3 dirt = vec3(0.0);
	float puddle = 0.0;
	float damp = soaked;
	float sulco = 0.0;
	vec2 gx = dFdx(uc);
	vec2 gy = dFdy(uc);
	if (bare > 0.04) { // no meio da mata não há lama nem poça: poupa três leituras
		nc = textureGrad(lama_n, uc, gx, gy).rgb;
		dirt = textureGrad(lama, uc, gx, gy).rgb;
		dirt = mix(dirt, vec3(dot(dirt, vec3(0.3, 0.6, 0.1))), 0.42) * mix(barro, leito, soaked); // menos laranja
		if (trail.b > 0.03) { // estrada: terra com cascalho
			nc = mix(nc, textureGrad(cascalho_n, uc, gx, gy).rgb, trail.b);
			dirt = mix(dirt, textureGrad(cascalho, uc, gx, gy).rgb * 0.92, trail.b);
		}
		mud = smoothstep(0.38, 0.62, bare + (n2 - 0.5) * 0.5 + (nc.b - bump.b) * 0.30);
		float low = textureLod(noise_tex, wpos.xz * vec2(0.055, 0.075) + 0.6, 0.0).r;
		// poças: partes baixas da trilha; em volta a terra fica molhada
		float deep = (low - 0.585) * 14.0 + (0.45 - nc.b) * 0.7;
		float worn = smoothstep(0.72, 0.95, path) * smoothstep(0.985, 0.998, wn.y) * wet;
		damp = max(smoothstep(-0.9, 0.2, deep) * worn, soaked);
		puddle = smoothstep(0.0, 0.16, deep) * worn;
		// sulco no meio da trilha: serpenteia, some e volta; com chuva, enche
		float meio = abs((trail.g - 0.5) * 4.0 + (n1 - 0.5) * 2.6 + (n2 - 0.5) * 1.5);
		sulco = (1.0 - smoothstep(0.06, 0.24 + 0.36 * low, meio)) * smoothstep(0.36, 0.52, low * 0.6 + n2 * 0.4) * smoothstep(0.10, 0.35, path) * step(0.9, wn.y);
		damp = max(damp, sulco * min(1.0, wet * 1.2));
		puddle = max(puddle, smoothstep(0.55, 0.80, sulco * (0.35 + 0.35 * wet) + (0.5 - nc.b) * 0.5));
		mud = max(mud, sulco * 0.8);
	}
	bump = mix(bump, nc, mud);
	vec3 c = mix(soil, dirt, mud) * (0.72 + 0.55 * n1) * (0.84 + 0.32 * n0) * tom;
	c *= (0.55 + 0.6 * bump.b) * (1.0 - 0.25 * sulco); // frestas mais escuras
#ifdef CHUVA
	damp = max(damp, 0.45 + 0.35 * n2); // folhiço encharcado
#endif
	c = mix(c, c * 0.5, damp);
	c = mata_neve(c, wn.y * (1.0 - 0.75 * mud) * (1.0 - soaked), n2 * 0.6 + bump.b * 0.5);
	ALBEDO = mix(c, vec3(0.035, 0.030, 0.022), puddle * 0.85);
	ROUGHNESS = mix(mix(mix(0.95, 0.82, stone), 0.5, damp), 0.08, puddle);
	SPECULAR = mix(mix(0.25, 0.5, damp), 0.8, puddle);
	vec2 tilt = (bump.rg * 2.0 - 1.0) * (1.0 - puddle) * (1.0 - 0.7 * sulco) * (1.0 - 0.6 * soaked);
#ifdef CHUVA
	if (puddle > 0.1) { tilt += mata_pingos(wpos.xz, TIME) * 0.22 * puddle * smoothstep(24.0, 7.0, distance(CAMERA_POSITION_WORLD, wpos)); }
#endif
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(tilt.x, 0.0, tilt.y, 0.0)).xyz * 1.1);
	FOG = mata_nevoa(wpos - CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD);
}
