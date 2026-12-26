shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// Só para models/fontes/arvores/imagens.gd: grava a cor sem luz (mode 0) ou a direção de cada ponto (mode 1).
uniform sampler2D skin : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tone = vec3(1.0);
uniform int mode = 0;
uniform bool leaf = false;
varying vec3 dir;

void vertex() { dir = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }

void fragment() {
	vec3 c = COLOR.rgb;
	if (leaf && COLOR.a > 0.5) {
		vec4 t = texture(skin, UV2);
		vec3 flat_n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		if (t.a * smoothstep(0.03, 0.22, abs(dot(flat_n, VIEW))) < 0.45) { discard; }
		c *= t.rgb * tone;
	} else if (!leaf) {
		c *= texture(skin, UV).rgb * tone * 0.85;
	}
	vec3 n = dir * 0.5 + 0.5;
	ALBEDO = mode == 0 ? c : mix(n / 12.92, pow((n + 0.055) / 1.055, vec3(2.4)), step(0.04045, n));
}
