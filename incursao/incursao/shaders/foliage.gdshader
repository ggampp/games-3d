shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled, ambient_light_disabled;
#include "res://shaders/ambiente.gdshaderinc"
// Folhagem com foto recortada e vento. UV.y = quanto a parte balança; UV2 = lugar na foto;
// COLOR.rgb = tom, COLOR.a = 0 nas partes sem foto (galho, cipó, colmo).
uniform sampler2D skin : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 tint : source_color = vec3(0.2, 0.32, 0.08); // cor das folhas que se soltam (breakables.gd)
uniform vec3 tone = vec3(1.0);
uniform vec3 glow = vec3(0.65, 0.75, 0.30); // luz que atravessa a folha
uniform float sway = 0.12;
uniform float edge = 0.0; // 1 = some com o cartão visto de perfil, que pareceria uma lâmina
uniform float fixed_shade = -1.0; // tom da copa que está caindo; -1 = sorteado pelo lugar

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float s = sin(TIME * 1.3 + w.x * 0.35 + w.z * 0.27) + 0.4 * sin(TIME * 3.1 + w.x * 1.7);
	VERTEX.xz += vec2(0.8, 0.5) * s * sway * UV.y;
	float dice = fract(sin(dot(MODEL_MATRIX[3].xz, vec2(12.9, 78.2))) * 43758.5);
	float shade = fixed_shade < 0.0 ? 0.75 + 0.5 * dice : fixed_shade;
	COLOR.rgb *= shade * mix(vec3(1.10, 1.0, 0.80), vec3(0.90, 1.0, 1.05), fract(dice * 7.0));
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
		float far = max(0.0, textureQueryLod(skin, UV2).x);
		if (t.a * (1.0 + far * 0.30) < 0.45) { discard; }
		c *= t.rgb * tone;
	}
	ALBEDO = c;
	BACKLIGHT = c * glow;
	ROUGHNESS = 0.6;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	EMISSION = mata_ambiente(c, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
}
