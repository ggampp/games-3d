shader_type spatial;
// Chão da mata: folhiço e musgo, com terra batida nas trilhas (mapa de máscara).
// Texturas *_n: R e G = relevo, B = altura, que decide qual material aparece na divisa.
uniform sampler2D path_mask : filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D folhico : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D folhico_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D musgo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D musgo_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D lama : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lama_n : filter_linear_mipmap, repeat_enable;
uniform float wet = 1.0; // 0 = sem poças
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
	float path = texture(path_mask, wpos.xz / map_size + 0.5).r;
	// cada material com seu tamanho e giro, para a repetição não alinhar
	vec2 ua = at * 0.36;
	vec2 ub = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * at * 0.44;
	vec2 uc = mat2(vec2(0.94, -0.34), vec2(0.34, 0.94)) * at * 0.31;
	vec3 na = texture(folhico_n, ua).rgb;
	vec3 nb = texture(musgo_n, ub).rgb;
	vec3 nc = texture(lama_n, uc).rgb;
	float green = smoothstep(0.35, 0.65, 0.5 + (n1 * 0.55 + n2 * 0.45 - 0.5) * 2.4 + (nb.b - na.b) * 0.35);
	vec3 soil = mix(texture(folhico, ua).rgb * 0.80, texture(musgo, ub).rgb * 0.85, green);
	vec3 bump = mix(na, nb, green);
	float mud = smoothstep(0.38, 0.62, path + (n2 - 0.5) * 0.5 + (nc.b - bump.b) * 0.30);
	vec3 dirt = texture(lama, uc).rgb;
	dirt = mix(dirt, vec3(dot(dirt, vec3(0.3, 0.6, 0.1))), 0.42); // menos laranja
	float low = texture(noise_tex, wpos.xz * vec2(0.055, 0.075) + 0.6).r;
	// poças: partes baixas da trilha; em volta a terra fica molhada
	float deep = (low - 0.585) * 14.0 + (0.45 - nc.b) * 0.7;
	float worn = smoothstep(0.72, 0.95, path) * step(0.5, wn.y) * wet;
	float damp = smoothstep(-0.9, 0.2, deep) * worn;
	float puddle = smoothstep(0.0, 0.16, deep) * worn;
	bump = mix(bump, nc, mud);
	vec3 c = mix(soil, dirt, mud) * (0.72 + 0.55 * n1);
	c *= 0.55 + 0.6 * bump.b; // frestas mais escuras
	c = mix(c, c * 0.5, damp);
	ALBEDO = mix(c, vec3(0.035, 0.030, 0.022), puddle * 0.85);
	ROUGHNESS = mix(mix(0.95, 0.5, damp), 0.04, puddle);
	SPECULAR = mix(mix(0.25, 0.5, damp), 0.8, puddle);
	vec2 tilt = (bump.rg * 2.0 - 1.0) * (1.0 - puddle);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(tilt.x, 0.0, tilt.y, 0.0)).xyz * 1.1);
}
